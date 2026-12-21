-- Stellar One 演示种子数据（仅本地 / 预览分支使用，不在生产执行）
-- 全部为虚构账号（example.com），不含真实客户资料。
-- 商品目录由迁移 / 商品定稿生成，不在这里写。

insert into auth.users (id, email, raw_user_meta_data) values
  ('a0000000-0000-4000-8000-000000000001', 'admin@example.com',     '{"full_name":"Demo Admin","locale":"zh"}'),
  ('a0000000-0000-4000-8000-000000000002', 'agent1@example.com',    '{"full_name":"Demo Agent One","locale":"en"}'),
  ('a0000000-0000-4000-8000-000000000003', 'agent2@example.com',    '{"full_name":"Demo Agent Two","locale":"ms"}'),
  ('a0000000-0000-4000-8000-000000000004', 'customer1@example.com', '{"full_name":"Demo Customer One","locale":"zh","role":"admin"}'),
  ('a0000000-0000-4000-8000-000000000005', 'customer2@example.com', '{"full_name":"Demo Customer Two","locale":"en"}')
on conflict (id) do nothing;
-- 注：customer1 的 metadata 故意带 "role":"admin"，触发器必须忽略它（测试防提权）

update public.so_profiles set role = 'admin' where id = 'a0000000-0000-4000-8000-000000000001';
update public.so_profiles set role = 'agent' where id in ('a0000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000003');

insert into public.so_agent_profiles (agent_id, referral_code) values
  ('a0000000-0000-4000-8000-000000000002', 'DEMOAG01'),
  ('a0000000-0000-4000-8000-000000000003', 'DEMOAG02')
on conflict do nothing;

insert into public.so_agent_customers (customer_id, agent_id, source) values
  ('a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000002', 'referral'),
  ('a0000000-0000-4000-8000-000000000005', 'a0000000-0000-4000-8000-000000000003', 'admin')
on conflict do nothing;

insert into public.so_banners (image_url, title_zh, title_en, title_ms, target_type, target_value, rank, is_active) values
  ('https://example.com/banner-1.png', '定制开发', 'Custom development', 'Pembangunan tersuai', 'custom', null, 10, true),
  ('https://example.com/banner-hidden.png', '未启用', 'Inactive', 'Tidak aktif', 'none', null, 20, false);
