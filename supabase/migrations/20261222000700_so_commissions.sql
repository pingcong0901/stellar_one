-- SO-M1 · 07 代理佣金（防预支、冷静期、提现门槛、财务审批）
-- 规则：
--  * 计佣基数 = 该笔实收中归属该商品的部分，扣除 Stripe 通道费（按金额比例分摊）、退款，再换算为不含税净额；
--  * 50% 订金单只按本期实收计佣（不按 100% 合同额），后续每期付款各自生成一条佣金；
--  * 每条佣金实收满 14 个自然日（cooling_off_until）后由 pending 转 available（so_release_commissions）；
--  * available 汇总达到 payout_threshold_sen（默认 RM100）才可提交财务审批，不足滚存；
--  * 只有管理员审批（approved）并线下银行转账后标记 paid；系统不自动打款。

create table public.so_commissions (
  id uuid primary key default gen_random_uuid(),
  agent_id uuid not null references public.so_agent_profiles (agent_id),
  source_type text not null check (source_type in ('order', 'milestone_payment')),
  source_id uuid not null,                        -- so_orders.id
  order_item_id uuid references public.so_order_items (id),
  sku text references public.so_products (sku),
  customer_id uuid references public.so_profiles (id) on delete set null,
  base_amount_sen bigint not null check (base_amount_sen >= 0),   -- 不含税实收净额
  commission_rate numeric(4, 3) not null check (commission_rate between 0.05 and 0.10),
  commission_sen bigint not null check (commission_sen >= 0),
  status text not null default 'pending' check (status in ('pending', 'available', 'approved', 'paid', 'reversed')),
  earned_at timestamptz not null default now(),
  cooling_off_until timestamptz not null,
  payout_threshold_sen bigint not null default 10000 check (payout_threshold_sen >= 0),
  approval_id uuid references public.so_approvals (id) on delete set null,
  approved_by uuid references public.so_profiles (id) on delete set null,
  approved_at timestamptz,
  paid_at timestamptz,
  payout_reference text check (char_length(payout_reference) <= 100),  -- 银行转账参考号
  reversed_at timestamptz,
  reversal_reason text check (char_length(reversal_reason) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source_type, source_id, order_item_id)
);
create index so_commissions_agent_status_idx on public.so_commissions (agent_id, status);
create index so_commissions_cooling_idx on public.so_commissions (cooling_off_until) where status = 'pending';
create trigger so_commissions_touch before update on public.so_commissions
  for each row execute function public.so_touch_updated_at();

-- 管理员只能做审批流里的状态迁移，并且必须留下审批人和时间；金额字段只读
create or replace function public.so_guard_commission_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if public.so_is_service() then
    return new;
  end if;
  if (to_jsonb(new) - array['status', 'approval_id', 'approved_by', 'approved_at', 'paid_at', 'payout_reference', 'updated_at'])
     is distinct from
     (to_jsonb(old) - array['status', 'approval_id', 'approved_by', 'approved_at', 'paid_at', 'payout_reference', 'updated_at']) then
    raise exception 'commission amounts are server-managed' using errcode = '42501';
  end if;
  if new.status is distinct from old.status then
    if not ((old.status = 'available' and new.status = 'approved')
         or (old.status = 'approved' and new.status = 'paid')) then
      raise exception 'invalid commission status change % -> %', old.status, new.status using errcode = '42501';
    end if;
    if new.status = 'approved' then
      new.approved_by := auth.uid();
      new.approved_at := now();
    elsif new.status = 'paid' then
      if new.payout_reference is null then
        raise exception 'payout_reference required' using errcode = '23514';
      end if;
      new.paid_at := now();
    end if;
  end if;
  return new;
end;
$$;
create trigger so_commissions_guard before update on public.so_commissions
  for each row execute function public.so_guard_commission_update();

alter table public.so_commissions enable row level security;

create policy so_commissions_read on public.so_commissions
  for select to authenticated using (agent_id = auth.uid() or public.so_is_admin());
create policy so_commissions_admin_update on public.so_commissions
  for update to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

revoke all on public.so_commissions from anon;
revoke insert, delete, truncate on public.so_commissions from authenticated;

-- 代理视图：可提现汇总（达到门槛才可申请）
create or replace view public.so_agent_commission_balances
with (security_invoker = true) as
select
  agent_id,
  coalesce(sum(commission_sen) filter (where status = 'pending'), 0) as pending_sen,
  coalesce(sum(commission_sen) filter (where status = 'available'), 0) as available_sen,
  coalesce(sum(commission_sen) filter (where status = 'approved'), 0) as approved_sen,
  coalesce(sum(commission_sen) filter (where status = 'paid'), 0) as paid_sen,
  coalesce(min(payout_threshold_sen), 10000) as payout_threshold_sen,
  coalesce(sum(commission_sen) filter (where status = 'available'), 0) >= coalesce(min(payout_threshold_sen), 10000) as can_request_payout
from public.so_commissions
group by agent_id;
revoke all on public.so_agent_commission_balances from anon;
