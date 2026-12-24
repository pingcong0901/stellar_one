-- SO-M1 权限矩阵越权负测 + 财务逻辑测试
-- 运行：scripts/test_supabase_local.sh（本地临时 Postgres，按顺序执行迁移 + seed + 本文件）
-- 任何一条失败都会 raise exception 并让脚本以非 0 退出。
\set ON_ERROR_STOP on
set client_min_messages = notice;

create schema so_test;
grant usage on schema so_test to anon, authenticated, service_role;

-- 期望查询结果行数
create function so_test.expect_count(p_label text, p_query text, p_expected int) returns void
language plpgsql as $$
declare n int;
begin
  execute 'select count(*) from (' || p_query || ') t' into n;
  if n <> p_expected then
    raise exception 'FAIL [%] expected % rows, got %', p_label, p_expected, n;
  end if;
  raise notice 'PASS [%]', p_label;
end $$;

-- 期望写操作被拒绝（报错，或影响 0 行）
create function so_test.expect_blocked(p_label text, p_stmt text) returns void
language plpgsql as $$
declare n int; v_err text;
begin
  begin
    execute p_stmt;
    get diagnostics n = row_count;
  exception when others then
    v_err := sqlstate || ' ' || sqlerrm;
  end;
  if v_err is null and n > 0 then
    raise exception 'FAIL [%] statement was allowed (% rows)', p_label, n;
  end if;
  raise notice 'PASS [%] blocked: %', p_label, coalesce(v_err, '0 rows');
end $$;

-- 期望写操作成功且影响行数 > 0
create function so_test.expect_ok(p_label text, p_stmt text) returns void
language plpgsql as $$
declare n int;
begin
  execute p_stmt;
  get diagnostics n = row_count;
  if n = 0 then
    raise exception 'FAIL [%] affected 0 rows', p_label;
  end if;
  raise notice 'PASS [%]', p_label;
end $$;

create function so_test.check(p_label text, p_ok boolean) returns void
language plpgsql as $$
begin
  if not coalesce(p_ok, false) then
    raise exception 'FAIL [%]', p_label;
  end if;
  raise notice 'PASS [%]', p_label;
end $$;

grant execute on all functions in schema so_test to anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 测试数据（以迁移执行者身份写入；测试商品为 TEST- 前缀，只存在于本地临时库）
-- ---------------------------------------------------------------------------
\set admin    '''a0000000-0000-4000-8000-000000000001'''
\set agent1   '''a0000000-0000-4000-8000-000000000002'''
\set agent2   '''a0000000-0000-4000-8000-000000000003'''
\set cust1    '''a0000000-0000-4000-8000-000000000004'''
\set cust2    '''a0000000-0000-4000-8000-000000000005'''

insert into public.so_products (sku, category, name_zh, name_en, name_ms, price_sen, deposit_ratio, rank) values
  ('TEST-WEB', 'website', '测试网站', 'Test website', 'Laman ujian', 300000, 1.00, 1),
  ('TEST-SYS', 'system', '测试系统', 'Test system', 'Sistem ujian', 1000000, 0.50, 2);
insert into public.so_products (sku, category, name_zh, name_en, name_ms, price_sen, is_active) values
  ('TEST-OFF', 'service', '已下架', 'Inactive', 'Tidak aktif', 10000, false);
insert into public.so_product_commissions (sku, commission_rate) values ('TEST-WEB', 0.10), ('TEST-SYS', 0.08);

select so_test.check('新用户 profile 自动创建，metadata 里的 role 被忽略',
  (select role from public.so_profiles where id = :cust1) = 'customer');

-- 订单：cust1（agent1 名下）买全款 + 订金商品；cust2 一张全款单
create temp table t_orders as
select 'o1'::text as k, public.so_create_order(:cust1, '[{"sku":"TEST-WEB","quantity":1},{"sku":"TEST-SYS","quantity":1}]') as r
union all
select 'o2', public.so_create_order(:cust2, '[{"sku":"TEST-WEB","quantity":2}]');
grant select on t_orders to anon, authenticated, service_role;

select so_test.check('订金单应收 = 3000 + 10000×50% = RM8000',
  (select (r ->> 'amount_due_sen')::bigint = 800000 and r ->> 'payment_stage' = 'deposit_50' from t_orders where k = 'o1'));
select so_test.check('合同总额 = RM13000',
  (select (r ->> 'contract_total_sen')::bigint = 1300000 from t_orders where k = 'o1'));
select so_test.check('订单归属代理取自服务端归属关系',
  (select agent_id = :agent1 from public.so_orders where id = (select (r ->> 'order_id')::uuid from t_orders where k = 'o1')));
select so_test.check('税率默认 0、含税',
  (select tax_rate = 0 and tax_amount_myr = 0 and is_tax_inclusive and subtotal_excl_tax_sen = contract_total_sen
   from public.so_orders where id = (select (r ->> 'order_id')::uuid from t_orders where k = 'o1')));

do $$ begin
  perform public.so_create_order('a0000000-0000-4000-8000-000000000004', '[{"sku":"TEST-OFF","quantity":1}]');
  raise exception 'FAIL [下架商品不可下单]';
exception when sqlstate 'P0001' then raise notice 'PASS [下架商品不可下单] %', sqlerrm;
end $$;
do $$ begin
  perform public.so_create_order('a0000000-0000-4000-8000-000000000004', '[{"sku":"TEST-WEB","quantity":0}]');
  raise exception 'FAIL [数量 0 被拒绝]';
exception when sqlstate 'P0001' then raise notice 'PASS [数量 0 被拒绝] %', sqlerrm;
end $$;
do $$ begin
  perform public.so_create_order('a0000000-0000-4000-8000-000000000004', '[{"sku":"TEST-WEB","quantity":1.5}]');
  raise exception 'FAIL [小数数量被拒绝]';
exception when sqlstate 'P0001' then raise notice 'PASS [小数数量被拒绝] %', sqlerrm;
end $$;
do $$ begin
  perform public.so_create_order('a0000000-0000-4000-8000-000000000004', '[{"sku":"TEST-WEB","quantity":1},{"sku":"TEST-WEB","quantity":1}]');
  raise exception 'FAIL [重复 sku 被拒绝]';
exception when sqlstate 'P0001' then raise notice 'PASS [重复 sku 被拒绝] %', sqlerrm;
end $$;
select so_test.check('失败的下单整单回滚，没有残留订单',
  (select count(*) = 2 from public.so_orders));

select public.so_attach_payment_intent((r ->> 'order_id')::uuid, 'pi_test_1') from t_orders where k = 'o1';
select public.so_attach_payment_intent((r ->> 'order_id')::uuid, 'pi_test_2') from t_orders where k = 'o2';

-- Stripe 成功回调：实收 RM8000，通道费 RM240
select so_test.check('payment_intent.succeeded 首次处理',
  public.so_apply_payment_succeeded('evt_1', 'pi_test_1', 800000, 24000) = 'ok');
select so_test.check('同一 event.id 重投被幂等忽略',
  public.so_apply_payment_succeeded('evt_1', 'pi_test_1', 800000, 24000) = 'duplicate');
select so_test.check('同一订单换 event.id 重复成功也不重复改单',
  public.so_apply_payment_succeeded('evt_1b', 'pi_test_1', 800000, 24000) like 'already_%');
select so_test.check('订金单支付后为 partially_paid，记录通道费与净额',
  (select status = 'partially_paid' and amount_paid_sen = 800000 and stripe_fee_myr = 240.00 and net_amount_myr = 7760.00
   from public.so_orders where payment_intent_id = 'pi_test_1'));
select so_test.check('只生成 1 张发票、1 条客户通知',
  (select count(*) = 1 from public.so_invoices) and
  (select count(*) = 1 from public.so_notifications where recipient_id = :cust1 and type = 'order_paid'));
select so_test.check('发票抬头/税字段',
  (select issuer_name = 'STELLAR TECH STUDIO' and issuer_reg_no = '202603215560' and tax_rate = 0 and is_tax_inclusive
     and total_paid_sen = 800000 and invoice_no like 'INV%' from public.so_invoices));
-- 佣金：净额 7760 按应收比例分摊：WEB 3000/8000、SYS 5000/8000
--   WEB 份额 = 776000×300000/800000 = 291000 → ×10% = 29100
--   SYS 份额 = 776000×500000/800000 = 485000 → ×8%  = 38800（只按订金实收，不按 RM10000 合同额）
select so_test.check('佣金按本期实收净额计提（订金单不按 100% 合同额）',
  (select string_agg(sku || ':' || base_amount_sen || ':' || commission_sen, ',' order by sku) from public.so_commissions)
  = 'TEST-SYS:485000:38800,TEST-WEB:291000:29100');
select so_test.check('佣金进入 14 天冷静期',
  (select bool_and(status = 'pending' and cooling_off_until > now() + interval '13 days 23 hours') from public.so_commissions));
select so_test.check('冷静期未到不解锁', public.so_release_commissions() = 0);
update public.so_commissions set cooling_off_until = now() - interval '1 minute' where sku = 'TEST-WEB';
select so_test.check('冷静期满解锁为 available', public.so_release_commissions() = 1);

-- 失败与退款
select so_test.check('cust2 订单支付失败', public.so_apply_payment_failed('evt_2', 'pi_test_2') = 'ok');
select so_test.check('失败事件重投幂等', public.so_apply_payment_failed('evt_2', 'pi_test_2') = 'duplicate');
select so_test.check('失败单状态 failed',
  (select status = 'failed' from public.so_orders where payment_intent_id = 'pi_test_2'));
select so_test.check('部分退款 RM4000 回调', public.so_apply_charge_refunded('evt_3', 'pi_test_1', 400000) = 'partial_refund');
select so_test.check('部分退款：未结算佣金按剩余比例下调',
  (select string_agg(commission_sen::text, ',' order by sku) from public.so_commissions) = '19400,14550');
select so_test.check('全额退款回调', public.so_apply_charge_refunded('evt_4', 'pi_test_1', 800000) = 'refunded');
select so_test.check('全额退款：订单 refunded、发票 refunded、未结算佣金冲回',
  (select status = 'refunded' from public.so_orders where payment_intent_id = 'pi_test_1')
  and (select bool_and(status = 'refunded') from public.so_invoices)
  and (select bool_and(status = 'reversed') from public.so_commissions));
select so_test.check('退款事件重投幂等', public.so_apply_charge_refunded('evt_4', 'pi_test_1', 800000) = 'duplicate');

-- 再做一张已付款单，供权限测试读取
create temp table t_o3 as select public.so_create_order(:cust1, '[{"sku":"TEST-WEB","quantity":1}]') as r;
grant select on t_o3 to anon, authenticated, service_role;
select public.so_attach_payment_intent((r ->> 'order_id')::uuid, 'pi_test_3') from t_o3;
select public.so_apply_payment_succeeded('evt_5', 'pi_test_3', 300000, 9000);
select so_test.check('全款单支付后为 paid',
  (select status = 'paid' from public.so_orders where payment_intent_id = 'pi_test_3'));

-- 限流
select public.so_rate_limit_hit('t', 3600, 2);
select public.so_rate_limit_hit('t', 3600, 2);
select so_test.check('限流：窗口内第 3 次被拒绝', not public.so_rate_limit_hit('t', 3600, 2));

-- AI 顾问落库
select so_test.check('AI 会话创建',
  public.so_ai_record_turn(:cust1, null, 'zh', '我想做一个预约系统', '好的，请问…', '{"title":"预约系统"}', false, 'v1') is not null);
select so_test.check('AI 对话与 brief 落库',
  (select count(*) = 2 from public.so_ai_messages)
  and (select disclaimer_accepted_at is not null from public.so_ai_consultations));
do $$ begin
  perform public.so_ai_record_turn('a0000000-0000-4000-8000-000000000005',
    (select id from public.so_ai_consultations limit 1), 'en', 'hi', 'hello', '{}', false, null);
  raise exception 'FAIL [不能往别人的 AI 会话写消息]';
exception when sqlstate 'P0001' then raise notice 'PASS [不能往别人的 AI 会话写消息] %', sqlerrm;
end $$;

-- 定制需求、报价、项目、线索、审批
insert into public.so_custom_requests (id, submitted_by, customer_id, agent_id, title, service_type, status) values
  ('c0000000-0000-4000-8000-000000000001', :cust1, :cust1, :agent1, 'Cust1 app', 'app', 'new'),
  ('c0000000-0000-4000-8000-000000000002', :cust2, :cust2, :agent2, 'Cust2 web', 'web', 'quoting');
insert into public.so_quotations (request_id, version, amount_sen, status) values
  ('c0000000-0000-4000-8000-000000000001', 1, 500000, 'draft'),
  ('c0000000-0000-4000-8000-000000000001', 2, 450000, 'sent'),
  ('c0000000-0000-4000-8000-000000000002', 1, 900000, 'sent');
insert into public.so_projects (id, name, customer_id, agent_id) values
  ('d0000000-0000-4000-8000-000000000001', 'Cust1 project', :cust1, :agent1),
  ('d0000000-0000-4000-8000-000000000002', 'Cust2 project', :cust2, :agent2);
insert into public.so_project_milestones (project_id, stage, title_en, payment_ratio) values
  ('d0000000-0000-4000-8000-000000000001', 'design', 'Design', 0.50),
  ('d0000000-0000-4000-8000-000000000002', 'design', 'Design', 0.50);
insert into public.so_leads (agent_id, company) values (:agent1, 'Lead A'), (:agent2, 'Lead B');
insert into public.so_approvals (kind, payload) values ('other', '{}');
insert into public.so_cart_items (user_id, sku, quantity) values (:cust1, 'TEST-WEB', 1), (:cust2, 'TEST-WEB', 1);
insert into public.so_favorites (user_id, sku) values (:cust1, 'TEST-WEB'), (:cust2, 'TEST-WEB');
insert into public.so_addresses (user_id, recipient, phone, line1, city) values
  (:cust1, 'Demo One', '000', 'Line 1', 'KL'), (:cust2, 'Demo Two', '000', 'Line 1', 'KL');
-- 一条 cust2 自己的佣金（agent2），供「代理只看本人佣金」测试
insert into public.so_commissions (agent_id, source_type, source_id, sku, customer_id, base_amount_sen, commission_rate,
                                   commission_sen, cooling_off_until, status)
select :agent2, 'order', id, 'TEST-WEB', :cust2, 100000, 0.05, 5000, now(), 'available'
from public.so_orders where payment_intent_id = 'pi_test_2';

-- ===========================================================================
-- 匿名 anon
-- ===========================================================================
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select so_test.expect_count('anon 只读已上架商品（下架的看不到）', $q$select * from public.so_products where sku like 'TEST-%'$q$, 2);
select so_test.expect_count('anon 只读启用的广告位', 'select * from public.so_banners', 1);
select so_test.expect_count('anon 只读分类', 'select * from public.so_product_categories', 4);
select so_test.expect_blocked('anon 读佣金比例', 'select * from public.so_product_commissions');
select so_test.expect_blocked('anon 读 profiles', 'select * from public.so_profiles');
select so_test.expect_blocked('anon 读订单', 'select * from public.so_orders');
select so_test.expect_blocked('anon 读发票', 'select * from public.so_invoices');
select so_test.expect_blocked('anon 读购物车', 'select * from public.so_cart_items');
select so_test.expect_blocked('anon 读需求', 'select * from public.so_custom_requests');
select so_test.expect_blocked('anon 读报价', 'select * from public.so_quotations');
select so_test.expect_blocked('anon 读 AI 会话', 'select * from public.so_ai_consultations');
select so_test.expect_blocked('anon 读项目', 'select * from public.so_projects');
select so_test.expect_blocked('anon 读佣金', 'select * from public.so_commissions');
select so_test.expect_blocked('anon 读线索', 'select * from public.so_leads');
select so_test.expect_blocked('anon 读推荐码', 'select * from public.so_agent_profiles');
select so_test.expect_blocked('anon 读通知', 'select * from public.so_notifications');
select so_test.expect_blocked('anon 读审批', 'select * from public.so_approvals');
select so_test.expect_blocked('anon 读 Stripe 事件', 'select * from public.so_stripe_events');
select so_test.expect_blocked('anon 改商品价格', $q$update public.so_products set price_sen = 1$q$);
select so_test.expect_blocked('anon 新增商品', $q$insert into public.so_products (sku, category, name_zh, name_en, name_ms, price_sen) values ('X1','ai','x','x','x',1)$q$);
select so_test.expect_blocked('anon 提交需求', $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type) values (null, null, 'x', 'app')$q$);
select so_test.expect_blocked('anon 调用下单函数', $q$select public.so_create_order('a0000000-0000-4000-8000-000000000004', '[]')$q$);
select so_test.expect_blocked('anon 查询别人的角色', $q$select public.so_role_of('a0000000-0000-4000-8000-000000000001')$q$);
reset role;

-- ===========================================================================
-- 客户 customer1
-- ===========================================================================
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000004', false);
select so_test.expect_count('客户只读本人 profile', 'select * from public.so_profiles', 1);
select so_test.expect_blocked('客户自改 role 提权', $q$update public.so_profiles set role = 'admin' where id = auth.uid()$q$);
select so_test.expect_blocked('客户自改会员等级', $q$update public.so_profiles set member_level = 'platinum' where id = auth.uid()$q$);
select so_test.expect_ok('客户可改本人姓名', $q$update public.so_profiles set full_name = 'Renamed' where id = auth.uid()$q$);
select so_test.expect_blocked('客户改别人 profile', $q$update public.so_profiles set full_name = 'x' where id = 'a0000000-0000-4000-8000-000000000005'$q$);
select so_test.expect_count('客户不可读佣金比例', 'select * from public.so_product_commissions', 0);
select so_test.expect_count('客户读不到已下架商品', $q$select * from public.so_products where sku = 'TEST-OFF'$q$, 0);
select so_test.expect_blocked('客户改商品价格', $q$update public.so_products set price_sen = 1$q$);
select so_test.expect_count('客户只读本人购物车', 'select * from public.so_cart_items', 1);
select so_test.expect_blocked('客户往别人购物车加东西', $q$insert into public.so_cart_items (user_id, sku) values ('a0000000-0000-4000-8000-000000000005', 'TEST-SYS')$q$);
select so_test.expect_blocked('客户删别人购物车', $q$delete from public.so_cart_items where user_id = 'a0000000-0000-4000-8000-000000000005'$q$);
select so_test.expect_ok('客户写本人购物车', $q$insert into public.so_cart_items (user_id, sku) values (auth.uid(), 'TEST-SYS')$q$);
select so_test.expect_blocked('购物车数量超过 99', $q$update public.so_cart_items set quantity = 100 where user_id = auth.uid()$q$);
select so_test.expect_count('客户只读本人收藏', 'select * from public.so_favorites', 1);
select so_test.expect_count('客户只读本人地址', 'select * from public.so_addresses', 1);
select so_test.expect_blocked('客户改别人地址', $q$update public.so_addresses set city = 'x' where user_id = 'a0000000-0000-4000-8000-000000000005'$q$);
select so_test.expect_count('客户只读本人订单', 'select * from public.so_orders', 2);
select so_test.expect_count('客户只读本人订单明细', 'select * from public.so_order_items', 3);
select so_test.expect_count('客户只读本人发票', 'select * from public.so_invoices', 2);
select so_test.expect_blocked('客户改订单金额', $q$update public.so_orders set amount_due_sen = 1 where user_id = auth.uid()$q$);
select so_test.expect_blocked('客户改订单状态', $q$update public.so_orders set status = 'paid' where user_id = auth.uid()$q$);
select so_test.expect_blocked('客户直接建订单', $q$insert into public.so_orders (order_no, user_id, contract_total_sen, subtotal_excl_tax_sen, amount_due_sen) values ('X', auth.uid(), 1, 1, 1)$q$);
select so_test.expect_blocked('客户删订单', $q$delete from public.so_orders$q$);
select so_test.expect_blocked('客户改发票', $q$update public.so_invoices set total_paid_sen = 1$q$);
select so_test.expect_blocked('客户调用下单函数', $q$select public.so_create_order(auth.uid(), '[{"sku":"TEST-WEB","quantity":1}]')$q$);
select so_test.expect_blocked('客户伪造支付成功', $q$select public.so_apply_payment_succeeded('evt_x', 'pi_test_3', 1, 0)$q$);
select so_test.expect_count('客户只读本人需求', 'select * from public.so_custom_requests', 1);
select so_test.expect_ok('客户为自己提交需求', $q$insert into public.so_custom_requests (submitted_by, customer_id, agent_id, title, service_type) values (auth.uid(), auth.uid(), 'a0000000-0000-4000-8000-000000000002', 'New', 'web')$q$);
select so_test.expect_blocked('客户替别人提交需求', $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type) values (auth.uid(), 'a0000000-0000-4000-8000-000000000005', 'x', 'web')$q$);
select so_test.expect_blocked('客户提交时自定状态', $q$insert into public.so_custom_requests (submitted_by, customer_id, agent_id, title, service_type, status) values (auth.uid(), auth.uid(), 'a0000000-0000-4000-8000-000000000002', 'x', 'web', 'approved')$q$);
select so_test.expect_blocked('客户提交时冒挂其他代理', $q$insert into public.so_custom_requests (submitted_by, customer_id, agent_id, title, service_type) values (auth.uid(), auth.uid(), 'a0000000-0000-4000-8000-000000000003', 'x', 'web')$q$);
select so_test.expect_blocked('客户改需求状态', $q$update public.so_custom_requests set status = 'approved'$q$);
select so_test.expect_count('客户只读已发送给本人的报价（不含草稿）', 'select * from public.so_quotations', 1);
select so_test.expect_blocked('客户改报价', $q$update public.so_quotations set amount_sen = 1$q$);
select so_test.expect_count('客户只读本人 AI 会话', 'select * from public.so_ai_consultations', 1);
select so_test.expect_blocked('客户直接写 AI 消息', $q$insert into public.so_ai_messages (consultation_id, role, content) select id, 'user', 'x' from public.so_ai_consultations$q$);
select so_test.expect_count('客户只读本人项目（手工建的）', 'select * from public.so_projects where order_id is null', 1);
select so_test.expect_count('客户只读本人项目里程碑（手工建的项目）', 'select m.* from public.so_project_milestones m join public.so_projects p on p.id = m.project_id where p.order_id is null', 1);
select so_test.expect_blocked('客户改项目进度', $q$update public.so_projects set progress = 1$q$);
select so_test.expect_count('客户不可读佣金', 'select * from public.so_commissions', 0);
select so_test.expect_count('客户不可读线索', 'select * from public.so_leads', 0);
select so_test.expect_count('客户不可读推荐码', 'select * from public.so_agent_profiles', 0);
select so_test.expect_count('客户不可读审批', 'select * from public.so_approvals', 0);
select so_test.expect_count('客户只读本人通知', 'select * from public.so_notifications', 4);
select so_test.expect_ok('客户可标记通知已读', $q$update public.so_notifications set is_read = true where recipient_id = auth.uid()$q$);
select so_test.expect_blocked('客户改通知内容', $q$update public.so_notifications set title_key = 'x' where recipient_id = auth.uid()$q$);
select so_test.expect_blocked('客户自建通知', $q$insert into public.so_notifications (recipient_id, type, title_key) values (auth.uid(), 'x', 'x')$q$);
select so_test.expect_blocked('客户读 Stripe 事件', 'select * from public.so_stripe_events');
select so_test.expect_blocked('客户读限流表', 'select * from public.so_rate_limits');
select so_test.expect_blocked('客户给自己建代理档案', $q$insert into public.so_agent_profiles (agent_id, referral_code) values (auth.uid(), 'HACK01')$q$);
select so_test.expect_blocked('客户给自己挂代理', $q$insert into public.so_agent_customers (customer_id, agent_id) values (auth.uid(), 'a0000000-0000-4000-8000-000000000003')$q$);
reset role;

-- ===========================================================================
-- 代理 agent1（名下客户 cust1）
-- ===========================================================================
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000002', false);
select so_test.expect_count('代理可读佣金比例', 'select * from public.so_product_commissions', 2);
select so_test.expect_blocked('代理改佣金比例', $q$update public.so_product_commissions set commission_rate = 0.10$q$);
select so_test.expect_count('代理读本人 + 名下客户 profile', 'select * from public.so_profiles', 2);
select so_test.expect_blocked('代理改名下客户 profile', $q$update public.so_profiles set full_name = 'x' where id = 'a0000000-0000-4000-8000-000000000004'$q$);
select so_test.expect_blocked('代理自升管理员', $q$update public.so_profiles set role = 'admin' where id = auth.uid()$q$);
select so_test.expect_count('代理只读名下客户订单', 'select * from public.so_orders', 2);
select so_test.expect_count('代理读不到非名下客户订单', $q$select * from public.so_orders where user_id = 'a0000000-0000-4000-8000-000000000005'$q$, 0);
select so_test.expect_blocked('代理改订单', $q$update public.so_orders set status = 'paid'$q$);
select so_test.expect_count('代理读不到客户购物车', 'select * from public.so_cart_items', 0);
select so_test.expect_count('代理读不到客户地址', 'select * from public.so_addresses', 0);
select so_test.expect_count('代理只读名下需求', 'select * from public.so_custom_requests', 2);
select so_test.expect_ok('代理为名下客户提交需求', $q$insert into public.so_custom_requests (submitted_by, customer_id, agent_id, title, service_type) values (auth.uid(), 'a0000000-0000-4000-8000-000000000004', auth.uid(), 'By agent', 'system')$q$);
select so_test.expect_blocked('代理为非名下客户提交需求', $q$insert into public.so_custom_requests (submitted_by, customer_id, agent_id, title, service_type) values (auth.uid(), 'a0000000-0000-4000-8000-000000000005', auth.uid(), 'x', 'system')$q$);
select so_test.expect_count('代理只读名下已发送报价', 'select * from public.so_quotations', 1);
select so_test.expect_count('代理读不到客户的 AI 会话', 'select * from public.so_ai_consultations', 0);
select so_test.expect_count('代理只读名下客户项目（手工建的）', 'select * from public.so_projects where order_id is null', 1);
select so_test.expect_count('代理只读本人佣金', 'select * from public.so_commissions', 3);
select so_test.expect_blocked('代理改佣金金额', $q$update public.so_commissions set commission_sen = 999999$q$);
select so_test.expect_blocked('代理把佣金改为已审批', $q$update public.so_commissions set status = 'approved'$q$);
select so_test.expect_count('代理只读本人线索', 'select * from public.so_leads', 1);
select so_test.expect_count('代理只读本人推荐码', 'select * from public.so_agent_profiles', 1);
select so_test.expect_blocked('代理改推荐码', $q$update public.so_agent_profiles set referral_code = 'VIP0001'$q$);
select so_test.expect_blocked('代理抢别人的客户', $q$update public.so_agent_customers set agent_id = auth.uid()$q$);
select so_test.expect_count('代理不可读审批', 'select * from public.so_approvals', 0);
select so_test.expect_count('代理只读本人通知', 'select * from public.so_notifications', 2);
reset role;

-- 代理 agent2：看不到 agent1 的客户
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000003', false);
select so_test.expect_count('agent2 读不到 cust1 订单', $q$select * from public.so_orders where user_id = 'a0000000-0000-4000-8000-000000000004'$q$, 0);
select so_test.expect_count('agent2 读不到 cust1 项目', $q$select * from public.so_projects where customer_id = 'a0000000-0000-4000-8000-000000000004'$q$, 0);
select so_test.expect_count('agent2 读不到 agent1 的佣金', $q$select * from public.so_commissions where agent_id = 'a0000000-0000-4000-8000-000000000002'$q$, 0);
select so_test.expect_count('agent2 只读本人佣金', 'select * from public.so_commissions', 1);
reset role;

-- 代理被停用后不再能看名下客户数据
update public.so_agent_profiles set status = 'suspended' where agent_id = :agent1;
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000002', false);
select so_test.expect_count('停用代理读不到名下客户订单', 'select * from public.so_orders', 0);
reset role;
update public.so_agent_profiles set status = 'active' where agent_id = :agent1;

-- ===========================================================================
-- 管理员
-- ===========================================================================
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000001', false);
select so_test.expect_count('管理员读全部订单', 'select * from public.so_orders', 3);
select so_test.expect_count('管理员读全部 profile', 'select * from public.so_profiles', 5);
select so_test.expect_count('管理员读审批', 'select * from public.so_approvals', 1);
select so_test.expect_count('管理员读草稿报价', 'select * from public.so_quotations', 3);
select so_test.expect_ok('管理员改商品价格', $q$update public.so_products set price_sen = 310000 where sku = 'TEST-WEB'$q$);
select so_test.expect_ok('管理员授予代理角色', $q$update public.so_profiles set role = 'agent' where id = 'a0000000-0000-4000-8000-000000000005'$q$);
select so_test.expect_ok('管理员改需求状态', $q$update public.so_custom_requests set status = 'quoting' where id = 'c0000000-0000-4000-8000-000000000001'$q$);
select so_test.expect_ok('管理员线下转账核销（改尾款方式）', $q$update public.so_orders set balance_payment_method = 'offline_transfer' where payment_intent_id = 'pi_test_3'$q$);
select so_test.expect_blocked('管理员也不能改订单金额', $q$update public.so_orders set amount_paid_sen = 1$q$);
select so_test.expect_blocked('管理员不能跳过 available 直接打款', $q$update public.so_commissions set status = 'paid', payout_reference = 'x' where status = 'reversed'$q$);
select so_test.expect_ok('管理员审批可提现佣金', $q$update public.so_commissions set status = 'approved' where status = 'available'$q$);
select so_test.check('审批留痕（审批人/时间）',
  (select bool_and(approved_by = 'a0000000-0000-4000-8000-000000000001' and approved_at is not null)
   from public.so_commissions where status = 'approved'));
select so_test.expect_blocked('标记已打款须填转账参考号', $q$update public.so_commissions set status = 'paid' where status = 'approved'$q$);
select so_test.expect_ok('管理员标记已打款', $q$update public.so_commissions set status = 'paid', payout_reference = 'BANK-REF-1' where status = 'approved'$q$);
reset role;

-- ===========================================================================
-- 删除账号
-- ===========================================================================
do $$ begin
  perform public.so_prepare_account_deletion('a0000000-0000-4000-8000-000000000002');
  raise exception 'FAIL [有未结佣金的代理不能直接删除账号]';
exception when sqlstate 'P0001' then raise notice 'PASS [有未结佣金的代理不能直接删除账号] %', sqlerrm;
end $$;
select public.so_prepare_account_deletion(:cust1);
delete from auth.users where id = :cust1;
select so_test.check('删除账号：个人数据清空，订单与发票保留且不再关联个人',
  (select count(*) = 0 from public.so_profiles where id = :cust1)
  and (select count(*) = 0 from public.so_cart_items where user_id = :cust1)
  and (select count(*) = 0 from public.so_addresses where user_id = :cust1)
  and (select count(*) = 0 from public.so_ai_consultations)
  and (select count(*) = 2 from public.so_orders where user_id is null)
  and (select count(*) = 2 from public.so_invoices where user_id is null));

-- ===========================================================================
-- 结构检查
-- ===========================================================================
select so_test.check('全部 so_ 表都启用了 RLS',
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname = 'public' and c.relkind = 'r' and c.relname like 'so\_%' and not c.relrowsecurity));
select so_test.check('没有对 anon/authenticated 无条件放行的策略',
  not exists (select 1 from pg_policies where schemaname = 'public' and tablename like 'so\_%'
              and (coalesce(qual, 'true') = 'true' and cmd in ('SELECT', 'UPDATE', 'DELETE', 'ALL')
                   or coalesce(with_check, qual, 'true') = 'true' and cmd in ('INSERT', 'UPDATE', 'ALL'))));
select so_test.check('迁移没有创建或触碰任何 sts_ 对象',
  not exists (select 1 from pg_class where relname like 'sts\_%')
  and not exists (select 1 from pg_proc where proname like 'sts\_%'));

\echo 'SO-M1 tests: ALL PASSED'
