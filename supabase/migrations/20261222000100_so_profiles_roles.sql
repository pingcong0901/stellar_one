-- SO-M1 · 01 用户与角色
-- Stellar One 的所有对象统一使用 so_ 前缀，放在 public schema（供 PostgREST 访问）。
-- 不触碰任何 sts_ 开头的对象。只做新增，无删除类操作。

-- 通用：updated_at 自动维护
create or replace function public.so_touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- 服务端可信上下文：service_role（Edge Function）或数据库超级用户 / 迁移执行者
create or replace function public.so_is_service()
returns boolean
language sql
stable
set search_path = ''
as $$
  select current_user not in ('anon', 'authenticated');
$$;

-- ---------------------------------------------------------------------------
-- so_profiles：每个 auth.users 一行。角色存在这里（服务端可改），
-- 不依赖客户端可改的 user_metadata。
-- ---------------------------------------------------------------------------
create table public.so_profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text check (char_length(full_name) <= 100),
  phone text check (char_length(phone) <= 32),
  avatar_url text check (char_length(avatar_url) <= 1024),
  role text not null default 'customer' check (role in ('customer', 'agent', 'admin')),
  member_level text not null default 'standard' check (member_level in ('standard', 'silver', 'gold', 'platinum')),
  locale text not null default 'zh' check (locale in ('zh', 'en', 'ms')),
  -- 删除账号：脱敏后保留一行以维持财务记录引用，见 so_prepare_account_deletion
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_profiles_role_idx on public.so_profiles (role);

create trigger so_profiles_touch before update on public.so_profiles
  for each row execute function public.so_touch_updated_at();

-- 角色判断：security definer，读 so_profiles，绕过 RLS，避免策略递归
create or replace function public.so_role_of(uid uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.role from public.so_profiles p where p.id = uid and p.deleted_at is null;
$$;

create or replace function public.so_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public.so_role_of(auth.uid()) = 'admin', false);
$$;

create or replace function public.so_is_agent()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public.so_role_of(auth.uid()) = 'agent', false);
$$;

-- 新用户注册：自动建 profile，角色固定 customer（忽略 metadata 里的 role）
create or replace function public.so_handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_locale text := coalesce(new.raw_user_meta_data ->> 'locale', 'zh');
begin
  if v_locale not in ('zh', 'en', 'ms') then
    v_locale := 'zh';
  end if;
  insert into public.so_profiles (id, full_name, locale, role)
  values (
    new.id,
    left(new.raw_user_meta_data ->> 'full_name', 100),
    v_locale,
    'customer'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger so_on_auth_user_created
  after insert on auth.users
  for each row execute function public.so_handle_new_user();

-- 防提权：非管理员、非服务端不能改 role / member_level / deleted_at
create or replace function public.so_guard_profile_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if public.so_is_service() or public.so_is_admin() then
    return new;
  end if;
  if new.role is distinct from old.role then
    raise exception 'so_profiles.role can only be changed by an admin' using errcode = '42501';
  end if;
  if new.member_level is distinct from old.member_level
     or new.deleted_at is distinct from old.deleted_at
     or new.id is distinct from old.id
     or new.created_at is distinct from old.created_at then
    raise exception 'protected so_profiles column' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger so_profiles_guard before update on public.so_profiles
  for each row execute function public.so_guard_profile_update();

alter table public.so_profiles enable row level security;

create policy so_profiles_select_self on public.so_profiles
  for select to authenticated
  using (id = auth.uid() or public.so_is_admin());

create policy so_profiles_update_self on public.so_profiles
  for update to authenticated
  using (id = auth.uid() or public.so_is_admin())
  with check (id = auth.uid() or public.so_is_admin());

create policy so_profiles_admin_insert on public.so_profiles
  for insert to authenticated
  with check (public.so_is_admin());

create policy so_profiles_admin_delete on public.so_profiles
  for delete to authenticated
  using (public.so_is_admin());

revoke all on public.so_profiles from anon;
