-- SO-M4：付款后自动建项目、定制需求预算区间（在 so_m3_test.sql 之后执行，复用 so_m1 的订单数据）
\set ON_ERROR_STOP on
set client_min_messages = notice;

-- customer3（so_m2 建的，未被删除）下一张订金单：TEST-WEB 全款 + TEST-SYS 订金
select so_test.check('customer3 下单',
  (select public.so_create_order('a0000000-0000-4000-8000-000000000006', '[{"sku":"TEST-WEB","quantity":1},{"sku":"TEST-SYS","quantity":1}]') is not null));
select public.so_attach_payment_intent(id, 'pi_test_m4') from public.so_orders
  where user_id = 'a0000000-0000-4000-8000-000000000006' and status = 'pending_payment' order by created_at desc limit 1;
select so_test.check('付款前没有项目',
  not exists (select 1 from public.so_projects p join public.so_orders o on o.id = p.order_id where o.payment_intent_id = 'pi_test_m4'));
do $$ declare r text; d bigint; begin
  select amount_due_sen into d from public.so_orders where payment_intent_id = 'pi_test_m4';
  r := public.so_apply_payment_succeeded('evt_m4', 'pi_test_m4', d, 0);
  if r <> 'ok' then raise exception 'FAIL [Stripe 成功回调] %', r; end if;
  raise notice 'PASS [Stripe 成功回调]';
end $$;

select so_test.check('首期款付款后，每个订单明细各建一个项目',
  (select count(*) = 2 from public.so_projects p join public.so_orders o on o.id = p.order_id where o.payment_intent_id = 'pi_test_m4'));
select so_test.check('项目归属下单客户和订单代理、合同额取明细金额、从需求分析开始',
  (select bool_and(p.customer_id = 'a0000000-0000-4000-8000-000000000006' and p.agent_id is not distinct from o.agent_id
                   and p.stage = 'discovery' and p.progress = 0 and p.status = 'in_progress' and p.start_date is not null)
     and sum(p.contract_total_sen) = max(o.contract_total_sen)
   from public.so_projects p join public.so_orders o on o.id = p.order_id where o.payment_intent_id = 'pi_test_m4'));
select so_test.check('每个自动项目有 5 个阶段里程碑，第一个进行中',
  (select bool_and(n = 5 and first_status = 'in_progress') from (
     select count(*) n, (array_agg(m.status order by m.rank))[1] first_status
     from public.so_projects p join public.so_orders o on o.id = p.order_id
     join public.so_project_milestones m on m.project_id = p.id
     where o.payment_intent_id = 'pi_test_m4' group by p.id) t));
select so_test.check('付款失败的订单不建项目',
  not exists (select 1 from public.so_projects p join public.so_orders o on o.id = p.order_id where o.payment_intent_id = 'pi_test_2'));

-- 状态来回变化也不重复建
update public.so_orders set status = 'failed' where payment_intent_id = 'pi_test_m4';
update public.so_orders set status = 'partially_paid' where payment_intent_id = 'pi_test_m4';
select so_test.check('状态再次变为已付款不重复建项目',
  (select count(*) = 2 from public.so_projects p join public.so_orders o on o.id = p.order_id where o.payment_intent_id = 'pi_test_m4'));

-- 客户在「项目」页能看到自动建的项目
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000006', false);
select so_test.check('客户能读到自己订单生成的项目',
  (select count(*) >= 2 from public.so_projects where order_id is not null));
select so_test.check('客户能读到这些项目的里程碑',
  (select count(*) >= 10 from public.so_project_milestones m join public.so_projects p on p.id = m.project_id where p.order_id is not null));

-- 预算区间
insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items, budget_min_sen, budget_max_sen)
  values (auth.uid(), auth.uid(), 'M4 budget', 'system', '[{"code":"oc-troubleshoot"}]', 500000, 1500000);
select so_test.check('客户提交需求可带预算区间',
  (select budget_min_sen = 500000 and budget_max_sen = 1500000 from public.so_custom_requests where title = 'M4 budget'));
select so_test.expect_blocked('预算最低高于最高',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items, budget_min_sen, budget_max_sen)
     values (auth.uid(), auth.uid(), 'M4 bad', 'system', '[{"code":"oc-troubleshoot"}]', 2000000, 1000000)$q$);
reset role;

\echo 'SO-M4 tests: ALL PASSED'
