-- SO-M1 · 05 定制需求、AI 顾问会话、报价

create table public.so_ai_consultations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.so_profiles (id) on delete cascade,
  locale text not null default 'en' check (char_length(locale) <= 16),
  brief jsonb,                                   -- 最近一次结构化需求建议
  ready boolean not null default false,
  disclaimer_accepted_at timestamptz,            -- 用户确认 AI 第三方提示/免责声明的时间
  disclaimer_version text check (char_length(disclaimer_version) <= 32),
  message_count int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_ai_consultations_user_idx on public.so_ai_consultations (user_id, created_at desc);
create trigger so_ai_consultations_touch before update on public.so_ai_consultations
  for each row execute function public.so_touch_updated_at();

create table public.so_ai_messages (
  id bigint generated always as identity primary key,
  consultation_id uuid not null references public.so_ai_consultations (id) on delete cascade,
  role text not null check (role in ('user', 'assistant')),
  content text not null check (char_length(content) between 1 and 8000),
  brief jsonb,
  created_at timestamptz not null default now()
);
create index so_ai_messages_consultation_idx on public.so_ai_messages (consultation_id, id);

create table public.so_custom_requests (
  id uuid primary key default gen_random_uuid(),
  submitted_by uuid references public.so_profiles (id) on delete set null,
  customer_id uuid references public.so_profiles (id) on delete set null,
  agent_id uuid references public.so_agent_profiles (agent_id) on delete set null,
  title text not null check (char_length(title) between 1 and 200),
  service_type text not null check (service_type in ('app', 'web', 'system', 'design')),
  budget_range text check (char_length(budget_range) <= 40),
  timeline text check (char_length(timeline) <= 40),
  description text not null default '' check (char_length(description) <= 8000),
  status text not null default 'new' check (status in ('new', 'quoting', 'approved', 'rejected')),
  source text not null default 'form' check (source in ('form', 'ai')),
  consultation_id uuid references public.so_ai_consultations (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_custom_requests_customer_idx on public.so_custom_requests (customer_id, created_at desc);
create index so_custom_requests_agent_idx on public.so_custom_requests (agent_id, created_at desc);
create trigger so_custom_requests_touch before update on public.so_custom_requests
  for each row execute function public.so_touch_updated_at();

create table public.so_quotations (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.so_custom_requests (id) on delete cascade,
  version int not null default 1 check (version >= 1),
  amount_sen bigint not null check (amount_sen > 0),
  currency text not null default 'myr' check (currency = 'myr'),
  notes text not null default '' check (char_length(notes) <= 8000),
  valid_until date,
  status text not null default 'draft' check (status in ('draft', 'sent', 'accepted', 'rejected')),
  created_by uuid references public.so_profiles (id) on delete set null,
  sent_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (request_id, version)
);
create trigger so_quotations_touch before update on public.so_quotations
  for each row execute function public.so_touch_updated_at();

-- 提交需求：客户只能为自己提交；代理只能为名下客户提交；状态必须是 new。
create or replace function public.so_custom_request_insert_ok(p_submitted_by uuid, p_customer uuid, p_agent uuid, p_status text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_submitted_by = auth.uid()
    and p_status = 'new'
    and (
      (public.so_role_of(auth.uid()) = 'customer' and p_customer = auth.uid() and p_agent is not distinct from public.so_agent_for(auth.uid()))
      or (public.so_role_of(auth.uid()) = 'agent' and p_agent = auth.uid() and public.so_is_agent_of(p_customer))
    );
$$;

-- RLS
alter table public.so_ai_consultations enable row level security;
alter table public.so_ai_messages enable row level security;
alter table public.so_custom_requests enable row level security;
alter table public.so_quotations enable row level security;

-- AI 会话：只读本人（代理也只读本人发起的），写入只经 custom-ai 函数
create policy so_ai_consultations_read on public.so_ai_consultations
  for select to authenticated using (user_id = auth.uid() or public.so_is_admin());
create policy so_ai_messages_read on public.so_ai_messages
  for select to authenticated using (exists (
    select 1 from public.so_ai_consultations c
    where c.id = consultation_id and (c.user_id = auth.uid() or public.so_is_admin())
  ));

create policy so_custom_requests_read on public.so_custom_requests
  for select to authenticated
  using (customer_id = auth.uid() or submitted_by = auth.uid()
         or public.so_is_agent_of(customer_id) or public.so_is_admin());
create policy so_custom_requests_insert on public.so_custom_requests
  for insert to authenticated
  with check (public.so_custom_request_insert_ok(submitted_by, customer_id, agent_id, status) or public.so_is_admin());
create policy so_custom_requests_admin on public.so_custom_requests
  for update to authenticated using (public.so_is_admin()) with check (public.so_is_admin());
create policy so_custom_requests_admin_delete on public.so_custom_requests
  for delete to authenticated using (public.so_is_admin());

-- 报价：客户/代理只看已发送（及之后状态）的报价
create policy so_quotations_read on public.so_quotations
  for select to authenticated
  using (
    public.so_is_admin()
    or (status in ('sent', 'accepted', 'rejected') and exists (
      select 1 from public.so_custom_requests r
      where r.id = request_id and (r.customer_id = auth.uid() or public.so_is_agent_of(r.customer_id))
    ))
  );
create policy so_quotations_admin on public.so_quotations
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

revoke all on public.so_ai_consultations, public.so_ai_messages, public.so_custom_requests, public.so_quotations from anon;
revoke insert, update, delete, truncate on public.so_ai_consultations, public.so_ai_messages from authenticated;
