-- SO-M1 · 03 商品目录、佣金比例、首页广告位
-- 金额统一用整数 sen（1 MYR = 100 sen），展示价为含税价（目前无 SST）。

create table public.so_product_categories (
  code text primary key check (code ~ '^[a-z_]{2,32}$'),
  name_zh text not null,
  name_en text not null,
  name_ms text not null,
  rank int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger so_product_categories_touch before update on public.so_product_categories
  for each row execute function public.so_touch_updated_at();

insert into public.so_product_categories (code, name_zh, name_en, name_ms, rank) values
  ('website', '网站', 'Websites', 'Laman Web', 10),
  ('system', '系统', 'Systems', 'Sistem', 20),
  ('ai', 'AI', 'AI', 'AI', 30),
  ('service', '服务', 'Services', 'Perkhidmatan', 40)
on conflict (code) do nothing;

create table public.so_products (
  sku text primary key check (sku ~ '^[A-Za-z0-9][A-Za-z0-9_-]{1,39}$'),
  category text not null references public.so_product_categories (code),
  name_zh text not null check (char_length(name_zh) <= 120),
  name_en text not null check (char_length(name_en) <= 120),
  name_ms text not null check (char_length(name_ms) <= 120),
  summary_zh text not null default '' check (char_length(summary_zh) <= 2000),
  summary_en text not null default '' check (char_length(summary_en) <= 2000),
  summary_ms text not null default '' check (char_length(summary_ms) <= 2000),
  price_sen bigint not null check (price_sen > 0),             -- 含税价，无「起」
  currency text not null default 'myr' check (currency = 'myr'),
  billing_type text not null default 'one_time' check (billing_type in ('one_time', 'yearly')),
  deposit_ratio numeric(3, 2) not null default 1.00 check (deposit_ratio in (1.00, 0.50)),
  delivery_zh text not null default '' check (char_length(delivery_zh) <= 200),
  delivery_en text not null default '' check (char_length(delivery_en) <= 200),
  delivery_ms text not null default '' check (char_length(delivery_ms) <= 200),
  stock int check (stock is null or stock >= 0),               -- null = 不限（服务类）
  sold_count int not null default 0 check (sold_count >= 0),
  rank int not null default 0,
  is_active boolean not null default true,
  cover_url text check (char_length(cover_url) <= 1024),
  published_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_products_category_rank_idx on public.so_products (category, rank) where is_active;
create trigger so_products_touch before update on public.so_products
  for each row execute function public.so_touch_updated_at();

-- 代理佣金比例：独立表，仅代理和管理员可读。比例数值不写入公开仓库，由管理员在后台配置。
create table public.so_product_commissions (
  sku text primary key references public.so_products (sku) on delete cascade,
  commission_rate numeric(4, 3) not null check (commission_rate between 0.05 and 0.10),
  updated_by uuid references public.so_profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger so_product_commissions_touch before update on public.so_product_commissions
  for each row execute function public.so_touch_updated_at();

create table public.so_banners (
  id uuid primary key default gen_random_uuid(),
  image_url text not null check (char_length(image_url) <= 1024),
  title_zh text not null default '',
  title_en text not null default '',
  title_ms text not null default '',
  target_type text not null default 'none' check (target_type in ('none', 'product', 'category', 'custom', 'url')),
  target_value text check (char_length(target_value) <= 1024),
  rank int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger so_banners_touch before update on public.so_banners
  for each row execute function public.so_touch_updated_at();

-- RLS
alter table public.so_product_categories enable row level security;
alter table public.so_products enable row level security;
alter table public.so_product_commissions enable row level security;
alter table public.so_banners enable row level security;

create policy so_product_categories_public_read on public.so_product_categories
  for select to anon, authenticated using (is_active or public.so_is_admin());
create policy so_product_categories_admin on public.so_product_categories
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_products_public_read on public.so_products
  for select to anon, authenticated using (is_active or public.so_is_admin());
create policy so_products_admin on public.so_products
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_product_commissions_read on public.so_product_commissions
  for select to authenticated using (public.so_is_agent() or public.so_is_admin());
create policy so_product_commissions_admin on public.so_product_commissions
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());
revoke all on public.so_product_commissions from anon;

create policy so_banners_public_read on public.so_banners
  for select to anon, authenticated using (is_active or public.so_is_admin());
create policy so_banners_admin on public.so_banners
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

-- 匿名只读：去掉 anon 的写权限（RLS 之外再加一层）
revoke insert, update, delete, truncate on public.so_product_categories, public.so_products, public.so_banners from anon;
