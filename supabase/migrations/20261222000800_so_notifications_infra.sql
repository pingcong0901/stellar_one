-- SO-M1 · 08 通知、Stripe 事件幂等表、限流表

create table public.so_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.so_profiles (id) on delete cascade,
  type text not null check (type ~ '^[a-z_]{2,40}$'),
  -- 三语文案走 shared/i18n/strings.tsv：只存 key 和参数，不存拼好的单语文本
  title_key text not null check (title_key ~ '^[a-z0-9_.]{2,80}$'),
  body_key text check (body_key ~ '^[a-z0-9_.]{2,80}$'),
  params jsonb not null default '{}'::jsonb,
  ref_type text check (ref_type in ('order', 'invoice', 'commission', 'custom_request', 'quotation', 'project', 'milestone')),
  ref_id uuid,
  is_read boolean not null default false,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index so_notifications_recipient_idx on public.so_notifications (recipient_id, created_at desc);
create index so_notifications_unread_idx on public.so_notifications (recipient_id) where not is_read;

-- 用户只能改已读状态
create or replace function public.so_guard_notification_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if public.so_is_service() or public.so_is_admin() then
    return new;
  end if;
  if (to_jsonb(new) - 'is_read' - 'read_at') is distinct from (to_jsonb(old) - 'is_read' - 'read_at') then
    raise exception 'only is_read can be changed' using errcode = '42501';
  end if;
  new.read_at := case when new.is_read then coalesce(new.read_at, now()) else null end;
  return new;
end;
$$;
create trigger so_notifications_guard before update on public.so_notifications
  for each row execute function public.so_guard_notification_update();

alter table public.so_notifications enable row level security;
create policy so_notifications_read on public.so_notifications
  for select to authenticated using (recipient_id = auth.uid() or public.so_is_admin());
create policy so_notifications_mark_read on public.so_notifications
  for update to authenticated
  using (recipient_id = auth.uid() or public.so_is_admin())
  with check (recipient_id = auth.uid() or public.so_is_admin());
create policy so_notifications_admin_insert on public.so_notifications
  for insert to authenticated with check (public.so_is_admin());
create policy so_notifications_admin_delete on public.so_notifications
  for delete to authenticated using (public.so_is_admin());
revoke all on public.so_notifications from anon;

-- 已处理的 Stripe webhook 事件（幂等）。仅服务端访问：开 RLS、不建策略、收回客户端权限。
create table public.so_stripe_events (
  event_id text primary key,
  type text not null,
  payment_intent_id text,
  result text,
  received_at timestamptz not null default now()
);
alter table public.so_stripe_events enable row level security;
revoke all on public.so_stripe_events from anon, authenticated;

-- 按用户限流（固定窗口计数）。仅服务端访问。
create table public.so_rate_limits (
  key text not null,
  window_start timestamptz not null,
  hits int not null default 0,
  primary key (key, window_start)
);
alter table public.so_rate_limits enable row level security;
revoke all on public.so_rate_limits from anon, authenticated;
