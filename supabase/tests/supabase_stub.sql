-- 本地测试用：在纯 Postgres 上模拟 Supabase 的角色、auth schema 和默认授权。
-- 只用于 scripts/test_supabase_local.sh，不要在线上执行。
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
grant anon, authenticated, service_role to current_user;

create schema auth;
grant usage on schema auth to anon, authenticated, service_role;
create table auth.users (
  id uuid primary key default gen_random_uuid(),
  email text unique,
  raw_user_meta_data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;
grant execute on function auth.uid() to anon, authenticated, service_role;

grant usage on schema public to anon, authenticated, service_role;
-- 与线上项目 ujmetvuyevkcutzkxhuw 一致（2026-12-23 查 pg_default_acl）：
-- postgres 建的新表只自动给 anon/authenticated/service_role TRUNCATE、REFERENCES、TRIGGER，
-- 不给 SELECT/INSERT/UPDATE/DELETE；新序列、新函数不给这三个角色任何权限。
-- 所以迁移必须显式 grant，不能依赖默认授权。
alter default privileges in schema public grant truncate, references, trigger on tables to anon, authenticated, service_role;
alter default privileges in schema public revoke execute on functions from public;
