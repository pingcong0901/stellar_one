-- SO-M1 · 04 购物车、收藏、地址、订单、订单明细、发票
-- 金额约定：*_sen 为整数 sen；按需求命名的 *_myr 字段为 numeric(12,2) 的 MYR。
-- 订单金额与状态只由服务端（Edge Function → security definer 函数）写入。

create table public.so_cart_items (
  user_id uuid not null references public.so_profiles (id) on delete cascade,
  sku text not null references public.so_products (sku) on delete cascade,
  quantity int not null default 1 check (quantity between 1 and 99),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, sku)
);
create trigger so_cart_items_touch before update on public.so_cart_items
  for each row execute function public.so_touch_updated_at();

create table public.so_favorites (
  user_id uuid not null references public.so_profiles (id) on delete cascade,
  sku text not null references public.so_products (sku) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, sku)
);

create table public.so_addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.so_profiles (id) on delete cascade,
  label text check (char_length(label) <= 50),
  recipient text not null check (char_length(recipient) <= 100),
  phone text not null check (char_length(phone) <= 32),
  company text check (char_length(company) <= 200),
  line1 text not null check (char_length(line1) <= 200),
  line2 text check (char_length(line2) <= 200),
  city text not null check (char_length(city) <= 100),
  state text check (char_length(state) <= 100),
  postcode text check (char_length(postcode) <= 16),
  country text not null default 'MY' check (country ~ '^[A-Z]{2}$'),
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_addresses_user_idx on public.so_addresses (user_id);
create unique index so_addresses_one_default on public.so_addresses (user_id) where is_default;
create trigger so_addresses_touch before update on public.so_addresses
  for each row execute function public.so_touch_updated_at();

create table public.so_orders (
  id uuid primary key default gen_random_uuid(),
  order_no text not null unique,
  user_id uuid references public.so_profiles (id) on delete set null,
  agent_id uuid references public.so_agent_profiles (agent_id) on delete set null,
  status text not null default 'pending_payment'
    check (status in ('pending_payment', 'paid', 'partially_paid', 'failed', 'cancelled', 'refunded')),
  contract_total_sen bigint not null check (contract_total_sen >= 0),       -- 合同总额（含税）
  subtotal_excl_tax_sen bigint not null check (subtotal_excl_tax_sen >= 0), -- 税前金额
  tax_rate numeric(5, 4) not null default 0 check (tax_rate >= 0 and tax_rate < 1),
  tax_amount_myr numeric(12, 2) not null default 0 check (tax_amount_myr >= 0),
  is_tax_inclusive boolean not null default true,
  amount_due_sen bigint not null check (amount_due_sen > 0),                -- 本次应收
  amount_paid_sen bigint not null default 0 check (amount_paid_sen >= 0),   -- 本次实收
  amount_refunded_sen bigint not null default 0 check (amount_refunded_sen >= 0),
  payment_stage text not null default 'full'
    check (payment_stage in ('full', 'deposit_50', 'milestone_30', 'final_20')),
  balance_payment_method text check (balance_payment_method in ('in_app_milestone', 'offline_transfer')),
  currency text not null default 'myr' check (currency = 'myr'),
  payment_intent_id text unique,
  stripe_fee_myr numeric(12, 2) check (stripe_fee_myr >= 0),
  net_amount_myr numeric(12, 2),
  parent_order_id uuid references public.so_orders (id) on delete set null, -- 里程碑/尾款单关联首单
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_orders_user_idx on public.so_orders (user_id, created_at desc);
create index so_orders_agent_idx on public.so_orders (agent_id, created_at desc);
create trigger so_orders_touch before update on public.so_orders
  for each row execute function public.so_touch_updated_at();

create table public.so_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.so_orders (id) on delete cascade,
  sku text not null references public.so_products (sku),
  name_snapshot jsonb not null,            -- {"zh":…, "en":…, "ms":…}
  unit_price_sen bigint not null check (unit_price_sen > 0),
  quantity int not null check (quantity between 1 and 99),
  deposit_ratio numeric(3, 2) not null check (deposit_ratio in (1.00, 0.50)),
  line_total_sen bigint not null check (line_total_sen > 0),  -- 单价 × 数量
  line_due_sen bigint not null check (line_due_sen > 0),      -- 本次应收 = 合同 × 收款比例
  created_at timestamptz not null default now()
);
create index so_order_items_order_idx on public.so_order_items (order_id);

create sequence public.so_invoice_seq;

create table public.so_invoices (
  id uuid primary key default gen_random_uuid(),
  invoice_no text not null unique,
  order_id uuid not null references public.so_orders (id),
  user_id uuid references public.so_profiles (id) on delete set null,
  subtotal_excl_tax_sen bigint not null check (subtotal_excl_tax_sen >= 0),
  tax_rate numeric(5, 4) not null default 0,
  tax_amount_myr numeric(12, 2) not null default 0,
  is_tax_inclusive boolean not null default true,
  total_paid_sen bigint not null check (total_paid_sen >= 0),
  currency text not null default 'myr' check (currency = 'myr'),
  payment_stage text not null check (payment_stage in ('full', 'deposit_50', 'milestone_30', 'final_20')),
  status text not null default 'issued' check (status in ('issued', 'void', 'refunded')),
  issuer_name text not null default 'STELLAR TECH STUDIO' check (issuer_name = 'STELLAR TECH STUDIO'),
  issuer_reg_no text not null default '202603215560',
  issuer_email text not null default 'support@stellartechstudio.com',
  issued_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index so_invoices_order_stage_uq on public.so_invoices (order_id, payment_stage);
create index so_invoices_user_idx on public.so_invoices (user_id, issued_at desc);
create trigger so_invoices_touch before update on public.so_invoices
  for each row execute function public.so_touch_updated_at();

-- 订单：客户端（含管理员）不能改金额、支付字段、归属；管理员只能改状态和尾款方式（如线下转账核销）
create or replace function public.so_guard_order_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if public.so_is_service() then
    return new;
  end if;
  if (new.id, new.order_no, new.user_id, new.agent_id, new.contract_total_sen, new.subtotal_excl_tax_sen,
      new.tax_rate, new.tax_amount_myr, new.is_tax_inclusive, new.amount_due_sen, new.amount_paid_sen,
      new.amount_refunded_sen, new.payment_stage, new.currency, new.payment_intent_id, new.stripe_fee_myr,
      new.net_amount_myr, new.parent_order_id, new.paid_at, new.created_at)
     is distinct from
     (old.id, old.order_no, old.user_id, old.agent_id, old.contract_total_sen, old.subtotal_excl_tax_sen,
      old.tax_rate, old.tax_amount_myr, old.is_tax_inclusive, old.amount_due_sen, old.amount_paid_sen,
      old.amount_refunded_sen, old.payment_stage, old.currency, old.payment_intent_id, old.stripe_fee_myr,
      old.net_amount_myr, old.parent_order_id, old.paid_at, old.created_at) then
    raise exception 'order amounts and payment fields are server-managed' using errcode = '42501';
  end if;
  return new;
end;
$$;
create trigger so_orders_guard before update on public.so_orders
  for each row execute function public.so_guard_order_update();

-- 发票：客户端只有管理员可改状态（作废），其余字段只读
create or replace function public.so_guard_invoice_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if public.so_is_service() then
    return new;
  end if;
  if (to_jsonb(new) - 'status' - 'updated_at') is distinct from (to_jsonb(old) - 'status' - 'updated_at') then
    raise exception 'invoice fields are server-managed' using errcode = '42501';
  end if;
  return new;
end;
$$;
create trigger so_invoices_guard before update on public.so_invoices
  for each row execute function public.so_guard_invoice_update();

-- RLS
alter table public.so_cart_items enable row level security;
alter table public.so_favorites enable row level security;
alter table public.so_addresses enable row level security;
alter table public.so_orders enable row level security;
alter table public.so_order_items enable row level security;
alter table public.so_invoices enable row level security;

create policy so_cart_items_own on public.so_cart_items
  for all to authenticated
  using (user_id = auth.uid() or public.so_is_admin())
  with check (user_id = auth.uid() or public.so_is_admin());

create policy so_favorites_own on public.so_favorites
  for all to authenticated
  using (user_id = auth.uid() or public.so_is_admin())
  with check (user_id = auth.uid() or public.so_is_admin());

create policy so_addresses_own on public.so_addresses
  for all to authenticated
  using (user_id = auth.uid() or public.so_is_admin())
  with check (user_id = auth.uid() or public.so_is_admin());

create policy so_orders_read on public.so_orders
  for select to authenticated
  using (user_id = auth.uid() or public.so_is_agent_of(user_id) or public.so_is_admin());
create policy so_orders_admin_update on public.so_orders
  for update to authenticated
  using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_order_items_read on public.so_order_items
  for select to authenticated
  using (exists (
    select 1 from public.so_orders o
    where o.id = order_id
      and (o.user_id = auth.uid() or public.so_is_agent_of(o.user_id) or public.so_is_admin())
  ));

create policy so_invoices_read on public.so_invoices
  for select to authenticated
  using (user_id = auth.uid() or public.so_is_agent_of(user_id) or public.so_is_admin());
create policy so_invoices_admin_update on public.so_invoices
  for update to authenticated
  using (public.so_is_admin()) with check (public.so_is_admin());

revoke all on public.so_cart_items, public.so_favorites, public.so_addresses,
  public.so_orders, public.so_order_items, public.so_invoices from anon;
revoke insert, delete, truncate on public.so_orders, public.so_order_items, public.so_invoices from authenticated;
revoke update on public.so_order_items from authenticated;
revoke all on sequence public.so_invoice_seq from anon, authenticated;
