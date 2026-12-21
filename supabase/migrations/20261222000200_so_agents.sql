-- SO-M1 · 02 代理、客户归属、线索、审批

create table public.so_agent_profiles (
  agent_id uuid primary key references public.so_profiles (id) on delete cascade,
  referral_code text not null unique check (referral_code ~ '^[A-Z0-9]{4,16}$'),
  status text not null default 'active' check (status in ('active', 'suspended', 'terminated')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger so_agent_profiles_touch before update on public.so_agent_profiles
  for each row execute function public.so_touch_updated_at();

create table public.so_agent_customers (
  customer_id uuid primary key references public.so_profiles (id) on delete cascade, -- 一个客户只归属一个代理
  agent_id uuid not null references public.so_agent_profiles (agent_id) on delete cascade,
  source text not null default 'referral' check (source in ('referral', 'admin', 'lead')),
  created_at timestamptz not null default now()
);
create index so_agent_customers_agent_idx on public.so_agent_customers (agent_id);

-- 当前用户是不是该客户的（在职）代理
create or replace function public.so_is_agent_of(p_customer uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.so_agent_customers ac
    join public.so_agent_profiles ap on ap.agent_id = ac.agent_id
    where ac.customer_id = p_customer
      and ac.agent_id = auth.uid()
      and ap.status = 'active'
      and public.so_role_of(auth.uid()) = 'agent'
  );
$$;

-- 客户当前归属的代理（服务端下单时用）
create or replace function public.so_agent_for(p_customer uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select ac.agent_id
  from public.so_agent_customers ac
  join public.so_agent_profiles ap on ap.agent_id = ac.agent_id
  where ac.customer_id = p_customer and ap.status = 'active';
$$;

create table public.so_leads (
  id uuid primary key default gen_random_uuid(),
  agent_id uuid not null references public.so_agent_profiles (agent_id) on delete cascade,
  company text check (char_length(company) <= 200),
  contact_name text check (char_length(contact_name) <= 100),
  contact_phone text check (char_length(contact_phone) <= 32),
  contact_email text check (char_length(contact_email) <= 254),
  interest text check (char_length(interest) <= 1000),
  status text not null default 'new' check (status in ('new', 'contacted', 'qualified', 'converted', 'lost')),
  converted_customer_id uuid references public.so_profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_leads_agent_idx on public.so_leads (agent_id);
create trigger so_leads_touch before update on public.so_leads
  for each row execute function public.so_touch_updated_at();

create table public.so_approvals (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('agent_application', 'role_change', 'commission_payout', 'refund', 'quotation', 'other')),
  target_table text,
  target_id uuid,
  requested_by uuid references public.so_profiles (id) on delete set null,
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  decided_by uuid references public.so_profiles (id) on delete set null,
  decided_at timestamptz,
  note text check (char_length(note) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_approvals_status_idx on public.so_approvals (status, created_at);
create trigger so_approvals_touch before update on public.so_approvals
  for each row execute function public.so_touch_updated_at();

-- RLS
alter table public.so_agent_profiles enable row level security;
alter table public.so_agent_customers enable row level security;
alter table public.so_leads enable row level security;
alter table public.so_approvals enable row level security;

create policy so_agent_profiles_read on public.so_agent_profiles
  for select to authenticated using (agent_id = auth.uid() or public.so_is_admin());
create policy so_agent_profiles_admin on public.so_agent_profiles
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_agent_customers_read on public.so_agent_customers
  for select to authenticated using (agent_id = auth.uid() or public.so_is_admin());
create policy so_agent_customers_admin on public.so_agent_customers
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_leads_read on public.so_leads
  for select to authenticated using (agent_id = auth.uid() or public.so_is_admin());
create policy so_leads_admin on public.so_leads
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_approvals_admin on public.so_approvals
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

revoke all on public.so_agent_profiles, public.so_agent_customers, public.so_leads, public.so_approvals from anon;

-- 代理可只读名下客户的 profile（基本信息）
create policy so_profiles_select_agent_customers on public.so_profiles
  for select to authenticated using (public.so_is_agent_of(id));
