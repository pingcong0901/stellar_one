-- SO-M3 定制功能价目测试（在 so_m2_test.sql 之后执行，复用 so_test 辅助函数和 customer3）
\set ON_ERROR_STOP on
set client_min_messages = notice;

select so_test.check('价目迁移写入 16 个分组、149 项功能',
  (select count(*) = 16 from public.so_custom_feature_groups) and (select count(*) = 149 from public.so_custom_features));
select so_test.check('所有功能三语名称和说明齐全、价格为正',
  not exists (select 1 from public.so_custom_features
              where price_sen <= 0 or name_zh = '' or name_en = '' or name_ms = ''
                 or desc_zh = '' or desc_en = '' or desc_ms = ''));
select so_test.check('名称里不写「起」（用 is_from 表示）',
  not exists (select 1 from public.so_custom_features where name_zh like '%起%'));

-- 匿名可读价目，不能写
set role anon;
select set_config('request.jwt.claim.sub', '', false);
select so_test.expect_count('anon 能读全部上架功能', $q$select 1 from public.so_custom_features$q$, 149);
select so_test.expect_blocked('anon 改功能价格', $q$update public.so_custom_features set price_sen = 1$q$);
reset role;

-- 客户不能改价目
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000006', false);
update public.so_custom_features set price_sen = 1 where code = 'app-ios';
reset role;
select so_test.check('客户改价格不生效（RLS 过滤）',
  (select price_sen = 688800 from public.so_custom_features where code = 'app-ios'));
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000006', false);
select so_test.expect_blocked('客户新增功能',
  $q$insert into public.so_custom_features (code, group_code, service_type, price_sen, name_zh, name_en, name_ms)
     values ('fake-item', 'app', 'app', 1, 'x', 'x', 'x')$q$);

-- 提交需求：客户端伪造的名称、价格、参考价、服务类型都被服务端重算
select so_test.expect_ok('客户按功能提交需求',
  $q$insert into public.so_custom_requests
       (submitted_by, customer_id, title, service_type, budget_range, estimate_once_sen, items)
     values (auth.uid(), auth.uid(), 'M3 picked', 'design', 'RM 1', 1,
       '[{"code":"app-ios","qty":5,"price_sen":1,"name_zh":"假"},
         {"code":"des-app-ui","qty":12},
         {"code":"mkt-seo"},
         {"code":"care-app"}]'::jsonb)$q$);
reset role;
select so_test.check('一次性参考价 = iOS 6,888 + UI 100×12（按价目表，忽略客户端价格和 iOS 的数量）',
  (select estimate_once_sen = 688800 + 10000 * 12 from public.so_custom_requests where title = 'M3 picked'));
select so_test.check('月费、年费分开计算',
  (select estimate_monthly_sen = 50000 and estimate_yearly_sen = 60000 from public.so_custom_requests where title = 'M3 picked'));
select so_test.check('快照来自价目表（名称、单价、数量）',
  (select items -> 0 ->> 'name_zh' = 'iOS 应用' and (items -> 0 ->> 'price_sen')::bigint = 688800
          and (items -> 0 ->> 'qty')::int = 1 and (items -> 1 ->> 'qty')::int = 12
     from public.so_custom_requests where title = 'M3 picked'));
select so_test.check('服务类型取第一项功能，预算显示参考起价',
  (select service_type = 'app' and budget_range = 'RM 8,088+' from public.so_custom_requests where title = 'M3 picked'));

set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000006', false);
select so_test.expect_blocked('不存在的功能 code',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items)
     values (auth.uid(), auth.uid(), 'x', 'app', '[{"code":"no-such"}]')$q$);
select so_test.expect_blocked('重复的功能',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items)
     values (auth.uid(), auth.uid(), 'x', 'app', '[{"code":"app-ios"},{"code":"app-ios"}]')$q$);
select so_test.expect_blocked('数量超过 999',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items)
     values (auth.uid(), auth.uid(), 'x', 'design', '[{"code":"des-web-ui","qty":1000}]')$q$);
select so_test.expect_blocked('数量为小数',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items)
     values (auth.uid(), auth.uid(), 'x', 'design', '[{"code":"des-web-ui","qty":2.5}]')$q$);
select so_test.expect_ok('不选功能也能提交（只写说明）',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, budget_range, description)
     values (auth.uid(), auth.uid(), 'M3 text only', 'web', '', 'just text')$q$);
reset role;
select so_test.check('不选功能时参考价为 0、保留客户端服务类型',
  (select estimate_once_sen = 0 and service_type = 'web' from public.so_custom_requests where title = 'M3 text only'));

-- 已下架功能不能再选
update public.so_custom_features set is_active = false where code = 'oc-troubleshoot';
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000006', false);
select so_test.expect_blocked('已下架的功能',
  $q$insert into public.so_custom_requests (submitted_by, customer_id, title, service_type, items)
     values (auth.uid(), auth.uid(), 'x', 'system', '[{"code":"oc-troubleshoot"}]')$q$);
reset role;
update public.so_custom_features set is_active = true where code = 'oc-troubleshoot';

-- 管理员改状态时参考价不能被顺手改掉
update public.so_custom_requests set status = 'quoting', estimate_once_sen = 1 where title = 'M3 picked';
select so_test.check('只改状态时参考价保持不变',
  (select status = 'quoting' and estimate_once_sen = 808800 from public.so_custom_requests where title = 'M3 picked'));

select so_test.check('新表都开了 RLS',
  (select bool_and(relrowsecurity) from pg_class where relname in ('so_custom_feature_groups', 'so_custom_features')));

\echo 'SO-M3 tests: ALL PASSED'
