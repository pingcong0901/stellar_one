-- SO-M1 · 09 服务端函数（只授权给 service_role，由 Edge Function 调用）
-- 下单、支付回写、退款冲回佣金、佣金解锁、限流、AI 会话落库。

-- 限流：固定窗口，返回 true 表示放行
create or replace function public.so_rate_limit_hit(p_key text, p_window_seconds int, p_max int)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_start timestamptz := to_timestamp(floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds);
  v_hits int;
begin
  insert into public.so_rate_limits as r (key, window_start, hits)
  values (p_key, v_start, 1)
  on conflict (key, window_start) do update set hits = r.hits + 1
  returning hits into v_hits;
  -- 顺手清理过期计数（约 1% 概率）
  if random() < 0.01 then
    delete from public.so_rate_limits where window_start < now() - interval '1 day';
  end if;
  return v_hits <= p_max;
end;
$$;

-- 下单：只接受 sku 与数量，价格一律读数据库。返回订单号与应收金额。
-- p_items: [{"sku": "...", "quantity": 1}, ...]
create or replace function public.so_create_order(p_user uuid, p_items jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order_id uuid := gen_random_uuid();
  v_order_no text;
  v_item record;
  v_product public.so_products;
  v_contract bigint := 0;
  v_due bigint := 0;
  v_has_deposit boolean := false;
  v_tax_rate numeric(5, 4) := 0;   -- 目前无 SST；展示价为含税价
  v_subtotal bigint;
begin
  if not exists (select 1 from public.so_profiles where id = p_user and deleted_at is null) then
    raise exception 'unknown_user' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'empty_cart' using errcode = 'P0001';
  end if;
  if jsonb_array_length(p_items) > 50 then
    raise exception 'too_many_items' using errcode = 'P0001';
  end if;

  v_order_no := 'SO' || to_char(now() at time zone 'Asia/Kuala_Lumpur', 'YYMMDD') || '-'
                || upper(substr(replace(v_order_id::text, '-', ''), 1, 8));

  -- 先插订单头（金额稍后回填），保证明细外键成立
  insert into public.so_orders (id, order_no, user_id, agent_id, contract_total_sen, subtotal_excl_tax_sen,
                                tax_rate, amount_due_sen)
  values (v_order_id, v_order_no, p_user, public.so_agent_for(p_user), 0, 0, v_tax_rate, 1);

  for v_item in
    select e ->> 'sku' as sku, e -> 'quantity' as qty_json
    from jsonb_array_elements(p_items) e
  loop
    if v_item.sku is null or jsonb_typeof(v_item.qty_json) <> 'number'
       or (v_item.qty_json #>> '{}')::numeric <> trunc((v_item.qty_json #>> '{}')::numeric)
       or (v_item.qty_json #>> '{}')::numeric not between 1 and 99 then
      raise exception 'invalid_item:%', coalesce(v_item.sku, '') using errcode = 'P0001';
    end if;
    select * into v_product from public.so_products p where p.sku = v_item.sku and p.is_active;
    if not found then
      raise exception 'invalid_item:%', v_item.sku using errcode = 'P0001';
    end if;
    if v_product.stock is not null and v_product.stock < (v_item.qty_json #>> '{}')::int then
      raise exception 'out_of_stock:%', v_item.sku using errcode = 'P0001';
    end if;
    begin
      insert into public.so_order_items (order_id, sku, name_snapshot, unit_price_sen, quantity, deposit_ratio,
                                         line_total_sen, line_due_sen)
      values (
        v_order_id, v_product.sku,
        jsonb_build_object('zh', v_product.name_zh, 'en', v_product.name_en, 'ms', v_product.name_ms),
        v_product.price_sen, (v_item.qty_json #>> '{}')::int, v_product.deposit_ratio,
        v_product.price_sen * (v_item.qty_json #>> '{}')::int,
        round(v_product.price_sen * (v_item.qty_json #>> '{}')::int * v_product.deposit_ratio)::bigint
      );
    exception when unique_violation then
      raise exception 'duplicate_item:%', v_item.sku using errcode = 'P0001';
    end;
    v_contract := v_contract + v_product.price_sen * (v_item.qty_json #>> '{}')::int;
    v_due := v_due + round(v_product.price_sen * (v_item.qty_json #>> '{}')::int * v_product.deposit_ratio)::bigint;
    v_has_deposit := v_has_deposit or v_product.deposit_ratio < 1;
  end loop;

  if (select count(distinct sku) from public.so_order_items where order_id = v_order_id)
     <> (select count(*) from public.so_order_items where order_id = v_order_id) then
    raise exception 'duplicate_item' using errcode = 'P0001';
  end if;

  v_subtotal := round(v_contract / (1 + v_tax_rate))::bigint;
  update public.so_orders set
    contract_total_sen = v_contract,
    subtotal_excl_tax_sen = v_subtotal,
    tax_amount_myr = (v_contract - v_subtotal) / 100.0,
    amount_due_sen = v_due,
    payment_stage = case when v_has_deposit then 'deposit_50' else 'full' end,
    balance_payment_method = null
  where id = v_order_id;

  return jsonb_build_object(
    'order_id', v_order_id,
    'order_no', v_order_no,
    'amount_due_sen', v_due,
    'contract_total_sen', v_contract,
    'payment_stage', case when v_has_deposit then 'deposit_50' else 'full' end,
    'currency', 'myr'
  );
end;
$$;

create or replace function public.so_attach_payment_intent(p_order uuid, p_payment_intent text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.so_orders set payment_intent_id = p_payment_intent
  where id = p_order and status = 'pending_payment' and payment_intent_id is null;
$$;

create or replace function public.so_mark_order_failed(p_order uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.so_orders set status = 'failed' where id = p_order and status = 'pending_payment';
$$;

-- 记录 Stripe 事件；重复返回 false
create or replace function public.so_claim_stripe_event(p_event_id text, p_type text, p_payment_intent text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.so_stripe_events (event_id, type, payment_intent_id) values (p_event_id, p_type, p_payment_intent)
  on conflict (event_id) do nothing;
  return found;
end;
$$;

-- payment_intent.succeeded：同一事务里完成「幂等登记 + 改单 + 发票 + 通知 + 佣金」，失败整体回滚，Stripe 会重投。
create or replace function public.so_apply_payment_succeeded(
  p_event_id text, p_payment_intent text, p_amount_received bigint, p_fee_sen bigint
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.so_orders;
  v_net bigint;
  v_invoice_id uuid;
  v_subtotal bigint;
  v_item record;
  v_rate numeric(4, 3);
  v_share bigint;
  v_base bigint;
  v_result text := 'ok';
  v_made int := 0;
begin
  if not public.so_claim_stripe_event(p_event_id, 'payment_intent.succeeded', p_payment_intent) then
    return 'duplicate';
  end if;

  select * into v_order from public.so_orders where payment_intent_id = p_payment_intent for update;
  if not found then
    update public.so_stripe_events set result = 'unknown_order' where event_id = p_event_id;
    return 'unknown_order';
  end if;
  if v_order.status not in ('pending_payment', 'failed') then
    update public.so_stripe_events set result = 'already_' || v_order.status where event_id = p_event_id;
    return 'already_' || v_order.status;
  end if;
  if p_amount_received <> v_order.amount_due_sen then
    v_result := 'amount_mismatch';   -- 仍按实收入账，留痕供财务核对
  end if;

  v_net := p_amount_received - coalesce(p_fee_sen, 0);

  update public.so_orders set
    status = case when payment_stage in ('full', 'final_20') then 'paid' else 'partially_paid' end,
    amount_paid_sen = p_amount_received,
    stripe_fee_myr = coalesce(p_fee_sen, 0) / 100.0,
    net_amount_myr = v_net / 100.0,
    paid_at = now()
  where id = v_order.id
  returning * into v_order;

  -- 库存与销量
  update public.so_products p set
    sold_count = p.sold_count + i.quantity,
    stock = case when p.stock is null then null else greatest(p.stock - i.quantity, 0) end
  from public.so_order_items i
  where i.order_id = v_order.id and i.sku = p.sku;

  -- 已付款商品移出购物车
  delete from public.so_cart_items c
  using public.so_order_items i
  where i.order_id = v_order.id and c.user_id = v_order.user_id and c.sku = i.sku;

  -- 发票
  v_subtotal := round(p_amount_received / (1 + v_order.tax_rate))::bigint;
  insert into public.so_invoices (invoice_no, order_id, user_id, subtotal_excl_tax_sen, tax_rate, tax_amount_myr,
                                  is_tax_inclusive, total_paid_sen, payment_stage)
  values (
    'INV' || to_char(now() at time zone 'Asia/Kuala_Lumpur', 'YYYYMM') || '-' || lpad(nextval('public.so_invoice_seq')::text, 6, '0'),
    v_order.id, v_order.user_id, v_subtotal, v_order.tax_rate, (p_amount_received - v_subtotal) / 100.0,
    v_order.is_tax_inclusive, p_amount_received, v_order.payment_stage
  )
  on conflict (order_id, payment_stage) do nothing
  returning id into v_invoice_id;

  if v_order.user_id is not null then
    insert into public.so_notifications (recipient_id, type, title_key, body_key, params, ref_type, ref_id)
    values (v_order.user_id, 'order_paid', 'notif_order_paid_title', 'notif_order_paid_body',
            jsonb_build_object('order_no', v_order.order_no, 'amount_sen', p_amount_received, 'currency', 'myr'),
            'order', v_order.id);
  end if;

  -- 佣金：按本期实收（不是合同总额）分摊到每个商品，扣通道费，换算不含税
  if v_order.agent_id is not null
     and exists (select 1 from public.so_agent_profiles where agent_id = v_order.agent_id and status = 'active') then
    for v_item in
      select i.id, i.sku, i.line_due_sen from public.so_order_items i where i.order_id = v_order.id
    loop
      select c.commission_rate into v_rate from public.so_product_commissions c where c.sku = v_item.sku;
      continue when v_rate is null;
      -- 该商品在本期实收中的份额（按应收比例分摊），再扣通道费
      v_share := floor(v_item.line_due_sen::numeric * v_net / v_order.amount_due_sen)::bigint;
      v_base := floor(v_share / (1 + v_order.tax_rate))::bigint;
      insert into public.so_commissions (agent_id, source_type, source_id, order_item_id, sku, customer_id,
                                         base_amount_sen, commission_rate, commission_sen, cooling_off_until)
      values (v_order.agent_id,
              case when v_order.payment_stage in ('milestone_30', 'final_20') then 'milestone_payment' else 'order' end,
              v_order.id, v_item.id, v_item.sku, v_order.user_id,
              v_base, v_rate, floor(v_base * v_rate)::bigint, now() + interval '14 days')
      on conflict (source_type, source_id, order_item_id) do nothing;
      if found then
        v_made := v_made + 1;
      end if;
    end loop;
    if v_made > 0 then
      insert into public.so_notifications (recipient_id, type, title_key, body_key, params, ref_type, ref_id)
      values (v_order.agent_id, 'commission_pending', 'notif_commission_pending_title', 'notif_commission_pending_body',
              jsonb_build_object('order_no', v_order.order_no), 'order', v_order.id);
    end if;
  end if;

  update public.so_stripe_events set result = v_result where event_id = p_event_id;
  return v_result;
end;
$$;

-- payment_intent.payment_failed
create or replace function public.so_apply_payment_failed(p_event_id text, p_payment_intent text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.so_orders;
begin
  if not public.so_claim_stripe_event(p_event_id, 'payment_intent.payment_failed', p_payment_intent) then
    return 'duplicate';
  end if;
  update public.so_orders set status = 'failed'
  where payment_intent_id = p_payment_intent and status = 'pending_payment'
  returning * into v_order;
  if not found then
    update public.so_stripe_events set result = 'ignored' where event_id = p_event_id;
    return 'ignored';
  end if;
  if v_order.user_id is not null then
    insert into public.so_notifications (recipient_id, type, title_key, body_key, params, ref_type, ref_id)
    values (v_order.user_id, 'order_payment_failed', 'notif_payment_failed_title', 'notif_payment_failed_body',
            jsonb_build_object('order_no', v_order.order_no), 'order', v_order.id);
  end if;
  update public.so_stripe_events set result = 'ok' where event_id = p_event_id;
  return 'ok';
end;
$$;

-- charge.refunded：p_amount_refunded 为该 charge 累计退款额（Stripe 的 amount_refunded）
create or replace function public.so_apply_charge_refunded(p_event_id text, p_payment_intent text, p_amount_refunded bigint)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.so_orders;
  v_full boolean;
  v_keep numeric;
begin
  if not public.so_claim_stripe_event(p_event_id, 'charge.refunded', p_payment_intent) then
    return 'duplicate';
  end if;
  select * into v_order from public.so_orders where payment_intent_id = p_payment_intent for update;
  if not found or v_order.amount_paid_sen = 0 then
    update public.so_stripe_events set result = 'ignored' where event_id = p_event_id;
    return 'ignored';
  end if;
  if p_amount_refunded <= v_order.amount_refunded_sen then
    update public.so_stripe_events set result = 'no_change' where event_id = p_event_id;
    return 'no_change';
  end if;

  v_full := p_amount_refunded >= v_order.amount_paid_sen;
  update public.so_orders set
    amount_refunded_sen = least(p_amount_refunded, amount_paid_sen),
    status = case when v_full then 'refunded' else status end
  where id = v_order.id;

  if v_full then
    update public.so_invoices set status = 'refunded' where order_id = v_order.id;
    update public.so_commissions set status = 'reversed', reversed_at = now(), reversal_reason = 'charge_refunded'
    where source_id = v_order.id and status in ('pending', 'available');
  else
    -- 部分退款：未结算佣金按剩余实收比例下调
    -- 相对上一次的剩余额计算，连续多次部分退款不会重复下调
    v_keep := (v_order.amount_paid_sen - p_amount_refunded)::numeric
              / (v_order.amount_paid_sen - v_order.amount_refunded_sen);
    update public.so_commissions set
      base_amount_sen = floor(base_amount_sen * v_keep),
      commission_sen = floor(floor(base_amount_sen * v_keep) * commission_rate),
      reversal_reason = 'partial_refund'
    where source_id = v_order.id and status in ('pending', 'available');
  end if;

  -- 已审批/已打款的佣金不能自动追回：生成审批单交财务处理
  if exists (select 1 from public.so_commissions where source_id = v_order.id and status in ('approved', 'paid')) then
    insert into public.so_approvals (kind, target_table, target_id, payload)
    values ('refund', 'so_orders', v_order.id,
            jsonb_build_object('reason', 'refund_after_commission_settled', 'amount_refunded_sen', p_amount_refunded));
  end if;

  if v_order.user_id is not null then
    insert into public.so_notifications (recipient_id, type, title_key, body_key, params, ref_type, ref_id)
    values (v_order.user_id, 'order_refunded', 'notif_order_refunded_title', 'notif_order_refunded_body',
            jsonb_build_object('order_no', v_order.order_no, 'amount_sen', p_amount_refunded, 'currency', 'myr'),
            'order', v_order.id);
  end if;
  update public.so_stripe_events set result = case when v_full then 'refunded' else 'partial_refund' end
  where event_id = p_event_id;
  return case when v_full then 'refunded' else 'partial_refund' end;
end;
$$;

-- 冷静期满 14 天的佣金解锁为 available（建议每日定时执行）
create or replace function public.so_release_commissions()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  update public.so_commissions c set status = 'available'
  from public.so_orders o
  where c.status = 'pending'
    and c.cooling_off_until <= now()
    and o.id = c.source_id
    and o.status in ('paid', 'partially_paid')
    and c.commission_sen > 0;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- AI 顾问：记录一轮对话（用户消息 + 助手回复 + brief），返回会话 id
create or replace function public.so_ai_record_turn(
  p_user uuid, p_consultation uuid, p_locale text, p_user_message text, p_reply text, p_brief jsonb, p_ready boolean,
  p_disclaimer_version text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := p_consultation;
begin
  if v_id is null then
    insert into public.so_ai_consultations (user_id, locale, disclaimer_accepted_at, disclaimer_version)
    values (p_user, coalesce(left(p_locale, 16), 'en'),
            case when p_disclaimer_version is not null then now() end, left(p_disclaimer_version, 32))
    returning id into v_id;
  elsif not exists (select 1 from public.so_ai_consultations where id = v_id and user_id = p_user) then
    raise exception 'consultation_not_found' using errcode = 'P0001';
  end if;

  insert into public.so_ai_messages (consultation_id, role, content) values (v_id, 'user', left(p_user_message, 8000));
  insert into public.so_ai_messages (consultation_id, role, content, brief) values (v_id, 'assistant', left(p_reply, 8000), p_brief);
  update public.so_ai_consultations set
    brief = p_brief,
    ready = coalesce(p_ready, false),
    message_count = message_count + 2,
    disclaimer_accepted_at = coalesce(disclaimer_accepted_at, case when p_disclaimer_version is not null then now() end),
    disclaimer_version = coalesce(disclaimer_version, left(p_disclaimer_version, 32))
  where id = v_id;
  return v_id;
end;
$$;

-- 只有 service_role 能调用以上函数
revoke execute on function
  public.so_rate_limit_hit(text, int, int),
  public.so_create_order(uuid, jsonb),
  public.so_attach_payment_intent(uuid, text),
  public.so_mark_order_failed(uuid),
  public.so_claim_stripe_event(text, text, text),
  public.so_apply_payment_succeeded(text, text, bigint, bigint),
  public.so_apply_payment_failed(text, text),
  public.so_apply_charge_refunded(text, text, bigint),
  public.so_release_commissions(),
  public.so_ai_record_turn(uuid, uuid, text, text, text, jsonb, boolean, text)
from public, anon, authenticated;

grant execute on function
  public.so_rate_limit_hit(text, int, int),
  public.so_create_order(uuid, jsonb),
  public.so_attach_payment_intent(uuid, text),
  public.so_mark_order_failed(uuid),
  public.so_claim_stripe_event(text, text, text),
  public.so_apply_payment_succeeded(text, text, bigint, bigint),
  public.so_apply_payment_failed(text, text),
  public.so_apply_charge_refunded(text, text, bigint),
  public.so_release_commissions(),
  public.so_ai_record_turn(uuid, uuid, text, text, text, jsonb, boolean, text)
to service_role;
