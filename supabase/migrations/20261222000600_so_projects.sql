-- SO-M1 · 06 项目与里程碑

create table public.so_projects (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 200),
  customer_id uuid references public.so_profiles (id) on delete set null,
  agent_id uuid references public.so_agent_profiles (agent_id) on delete set null,
  manager_id uuid references public.so_profiles (id) on delete set null,
  request_id uuid references public.so_custom_requests (id) on delete set null,
  order_id uuid references public.so_orders (id) on delete set null,
  contract_total_sen bigint check (contract_total_sen >= 0),
  stage text not null default 'discovery' check (stage in ('discovery', 'design', 'development', 'testing', 'launch')),
  progress numeric(4, 3) not null default 0 check (progress between 0 and 1),
  status text not null default 'in_progress' check (status in ('in_progress', 'review', 'completed')),
  start_date date,
  due_date date,
  version text check (char_length(version) <= 32),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_projects_customer_idx on public.so_projects (customer_id);
create index so_projects_agent_idx on public.so_projects (agent_id);
create trigger so_projects_touch before update on public.so_projects
  for each row execute function public.so_touch_updated_at();

create table public.so_project_milestones (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.so_projects (id) on delete cascade,
  stage text not null check (stage in ('discovery', 'design', 'development', 'testing', 'launch')),
  title_zh text not null default '',
  title_en text not null default '',
  title_ms text not null default '',
  planned_date date,
  completed_date date,
  status text not null default 'pending' check (status in ('pending', 'in_progress', 'done')),
  payment_ratio numeric(3, 2) check (payment_ratio in (0.50, 0.30, 0.20)),  -- 50/30/20 里程碑付款
  payment_order_id uuid references public.so_orders (id) on delete set null,
  rank int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_project_milestones_project_idx on public.so_project_milestones (project_id, rank);
create trigger so_project_milestones_touch before update on public.so_project_milestones
  for each row execute function public.so_touch_updated_at();

alter table public.so_projects enable row level security;
alter table public.so_project_milestones enable row level security;

create policy so_projects_read on public.so_projects
  for select to authenticated
  using (customer_id = auth.uid() or public.so_is_agent_of(customer_id) or public.so_is_admin());
create policy so_projects_admin on public.so_projects
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_project_milestones_read on public.so_project_milestones
  for select to authenticated
  using (exists (
    select 1 from public.so_projects p
    where p.id = project_id
      and (p.customer_id = auth.uid() or public.so_is_agent_of(p.customer_id) or public.so_is_admin())
  ));
create policy so_project_milestones_admin on public.so_project_milestones
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

revoke all on public.so_projects, public.so_project_milestones from anon;
