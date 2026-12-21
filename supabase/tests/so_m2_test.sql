-- SO-M2 商品目录测试（在 so_m1_test.sql 之后执行，复用 so_test 辅助函数）
\set ON_ERROR_STOP on
set client_min_messages = notice;

-- 16 个标准 SKU（排除 M1 测试自己插入的 TEST-*）
create temp view so_m2_catalog as
  select * from public.so_products where sku not like 'TEST-%';
grant select on so_m2_catalog to anon, authenticated;

select so_test.check('目录迁移写入 16 个标准 SKU', (select count(*) = 16 from so_m2_catalog));
select so_test.check('16 个 SKU 全部上架、币种 MYR',
  (select bool_and(is_active and currency = 'myr') from so_m2_catalog));
select so_test.check('四个分类都有商品',
  (select count(distinct category) = 4 from so_m2_catalog));
select so_test.check('RM3,000 及以下全款、RM3,888 及以上 50% 订金',
  (select bool_and(case when price_sen <= 300000 then deposit_ratio = 1.00
                        when price_sen >= 388800 then deposit_ratio = 0.50 else false end) from so_m2_catalog));
select so_test.check('没有价格落在 RM3,000–RM3,888 之间',
  not exists (select 1 from so_m2_catalog where price_sen > 300000 and price_sen < 388800));
select so_test.check('三语名称不带「起」/from/dari',
  not exists (select 1 from so_m2_catalog
              where name_zh like '%起%' or name_en ~* '\mfrom\M' or name_ms ~* '\mdari\M'));
select so_test.check('年度维护按年计费、其余一次性',
  (select bool_and(billing_type = case when sku = 'svc-care-system' then 'yearly' else 'one_time' end) from so_m2_catalog));
select so_test.check('排序 rank 1–16 不重复',
  (select count(distinct rank) = 16 and min(rank) = 1 and max(rank) = 16 from so_m2_catalog));
select so_test.check('公开目录迁移不写佣金比例',
  not exists (select 1 from public.so_product_commissions where sku not like 'TEST-%'));

set role anon;
select set_config('request.jwt.claim.sub', '', false);
select so_test.expect_count('anon 能读 16 个标准 SKU', $q$select 1 from public.so_products where sku not like 'TEST-%'$q$, 16);
select so_test.expect_blocked('anon 读佣金比例', $q$select * from public.so_product_commissions$q$);
reset role;

-- 客户提交定制需求：不填 agent_id 时服务端补上归属代理
-- （M1 测试结束时已没有客户角色的演示账号，这里新建一个归属 agent2 的客户）
insert into auth.users (id, email, raw_user_meta_data) values
  ('a0000000-0000-4000-8000-000000000006', 'customer3@example.com', '{"full_name":"Demo Customer Three","locale":"en"}');
insert into public.so_agent_customers (customer_id, agent_id, source) values
  ('a0000000-0000-4000-8000-000000000006', 'a0000000-0000-4000-8000-000000000003', 'admin');
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000006', false);
select so_test.expect_ok('有归属代理的客户不填 agent_id 也能提交需求',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, budget_range, timeline)
     values (auth.uid(), auth.uid(), 'M2 app request', 'app', 'RM 5k–20k', '3m')$q$);
select so_test.expect_blocked('客户显式冒挂其他代理仍被拒绝',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, agent_id, title, service_type)
     values (auth.uid(), auth.uid(), 'a0000000-0000-4000-8000-000000000002', 'x', 'web')$q$);
reset role;
select so_test.check('服务端补上的是该客户的归属代理',
  (select agent_id = 'a0000000-0000-4000-8000-000000000003' from public.so_custom_requests where title = 'M2 app request'));

-- 代理可读名下客户的姓名（App 里代理选客户用）
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000003', false);
select so_test.expect_count('代理读名下客户姓名', $q$select full_name from public.so_profiles where id = 'a0000000-0000-4000-8000-000000000006'$q$, 1);
select so_test.expect_count('代理读不到非名下客户', $q$select full_name from public.so_profiles where id = 'a0000000-0000-4000-8000-000000000001'$q$, 0);
reset role;

\echo 'SO-M2 tests: ALL PASSED'
