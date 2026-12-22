-- SO-M3 · 13 定制页功能价目：客户按功能点选，服务端按价目表计算参考价
--
-- 价目数据见下一个迁移（由 shared/catalog/custom_features.json 生成）。
-- 价格只在 so_custom_features.price_sen（整数 sen，参考起价）；客户端提交需求只传功能 code 和数量，
-- so_custom_requests 的功能快照与参考价由 BEFORE 触发器按价目表重算，客户端传来的名称、价格一律忽略。
-- 只新增表、列、函数、触发器和策略；没有删除类操作。

create table public.so_custom_feature_groups (
  code text primary key check (code ~ '^[a-z][a-z0-9-]{1,39}$'),
  service_type text not null check (service_type in ('app', 'web', 'system', 'design')),
  symbol text not null default 'square.grid.2x2' check (char_length(symbol) <= 64),   -- SF Symbol 名，Android 按 code 选图标
  name_zh text not null check (char_length(name_zh) between 1 and 120),
  name_en text not null check (char_length(name_en) between 1 and 120),
  name_ms text not null check (char_length(name_ms) between 1 and 120),
  rank int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger so_custom_feature_groups_touch before update on public.so_custom_feature_groups
  for each row execute function public.so_touch_updated_at();

create table public.so_custom_features (
  code text primary key check (code ~ '^[a-z][a-z0-9-]{1,39}$'),
  group_code text not null references public.so_custom_feature_groups (code),
  service_type text not null check (service_type in ('app', 'web', 'system', 'design')),
  -- once：一次性；page / screen / video / hour：按数量计；month / year：周期费用（不乘数量）
  unit text not null default 'once' check (unit in ('once', 'page', 'screen', 'video', 'hour', 'month', 'year')),
  is_from boolean not null default true,                       -- 价目表标「起」
  price_sen bigint not null check (price_sen > 0),
  currency text not null default 'myr' check (currency = 'myr'),
  name_zh text not null check (char_length(name_zh) between 1 and 120),
  name_en text not null check (char_length(name_en) between 1 and 120),
  name_ms text not null check (char_length(name_ms) between 1 and 120),
  desc_zh text not null default '' check (char_length(desc_zh) <= 2000),
  desc_en text not null default '' check (char_length(desc_en) <= 2000),
  desc_ms text not null default '' check (char_length(desc_ms) <= 2000),
  rank int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index so_custom_features_group_rank_idx on public.so_custom_features (group_code, rank) where is_active;
create trigger so_custom_features_touch before update on public.so_custom_features
  for each row execute function public.so_touch_updated_at();

alter table public.so_custom_feature_groups enable row level security;
alter table public.so_custom_features enable row level security;

create policy so_custom_feature_groups_public_read on public.so_custom_feature_groups
  for select to anon, authenticated using (is_active or public.so_is_admin());
create policy so_custom_feature_groups_admin on public.so_custom_feature_groups
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

create policy so_custom_features_public_read on public.so_custom_features
  for select to anon, authenticated using (is_active or public.so_is_admin());
create policy so_custom_features_admin on public.so_custom_features
  for all to authenticated using (public.so_is_admin()) with check (public.so_is_admin());

revoke insert, update, delete, truncate on public.so_custom_feature_groups, public.so_custom_features from anon;

-- 需求单上的功能快照与参考价（只由触发器写入）
alter table public.so_custom_requests
  add column items jsonb not null default '[]'::jsonb check (jsonb_typeof(items) = 'array'),
  add column estimate_once_sen bigint not null default 0 check (estimate_once_sen >= 0),
  add column estimate_monthly_sen bigint not null default 0 check (estimate_monthly_sen >= 0),
  add column estimate_yearly_sen bigint not null default 0 check (estimate_yearly_sen >= 0);

-- 客户端只需给 items = [{"code": "...", "qty": n}]；触发器按价目表重建快照：
-- [{code, qty, unit, is_from, price_sen, name_zh, name_en, name_ms}]，并计算三项参考价。
-- 非法 code、已下架、重复、超过 60 项、数量越界一律报错（整条插入失败）。
create or replace function public.so_price_custom_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  entry jsonb;
  feature public.so_custom_features%rowtype;
  qty int;
  seen text[] := '{}';
  snapshot jsonb := '[]'::jsonb;
  once_sen bigint := 0;
  monthly_sen bigint := 0;
  yearly_sen bigint := 0;
  first_type text;
begin
  if tg_op = 'UPDATE' and new.items is not distinct from old.items then
    -- 金额字段跟随 items，不能单独改
    new.estimate_once_sen := old.estimate_once_sen;
    new.estimate_monthly_sen := old.estimate_monthly_sen;
    new.estimate_yearly_sen := old.estimate_yearly_sen;
    return new;
  end if;

  if new.items is null or jsonb_typeof(new.items) <> 'array' then
    raise exception 'items must be an array' using errcode = '22023';
  end if;
  if jsonb_array_length(new.items) > 60 then
    raise exception 'too many items' using errcode = '22023';
  end if;

  for entry in select value from jsonb_array_elements(new.items) loop
    if jsonb_typeof(entry) <> 'object' or jsonb_typeof(entry -> 'code') <> 'string' then
      raise exception 'invalid item' using errcode = '22023';
    end if;
    select * into feature from public.so_custom_features f
      where f.code = entry ->> 'code' and f.is_active;
    if not found then
      raise exception 'unknown feature %', entry ->> 'code' using errcode = '22023';
    end if;
    if feature.code = any (seen) then
      raise exception 'duplicate feature %', feature.code using errcode = '22023';
    end if;
    seen := seen || feature.code;

    if feature.unit in ('page', 'screen', 'video', 'hour') then
      if entry ? 'qty' and jsonb_typeof(entry -> 'qty') <> 'number' then
        raise exception 'invalid qty' using errcode = '22023';
      end if;
      qty := coalesce((entry ->> 'qty')::numeric, 1)::int;
      if qty < 1 or qty > 999 or (entry ->> 'qty')::numeric <> qty then
        raise exception 'invalid qty' using errcode = '22023';
      end if;
    else
      qty := 1;
    end if;

    if feature.unit = 'month' then
      monthly_sen := monthly_sen + feature.price_sen;
    elsif feature.unit = 'year' then
      yearly_sen := yearly_sen + feature.price_sen;
    else
      once_sen := once_sen + feature.price_sen * qty;
    end if;
    first_type := coalesce(first_type, feature.service_type);

    snapshot := snapshot || jsonb_build_array(jsonb_build_object(
      'code', feature.code, 'qty', qty, 'unit', feature.unit, 'is_from', feature.is_from,
      'price_sen', feature.price_sen,
      'name_zh', feature.name_zh, 'name_en', feature.name_en, 'name_ms', feature.name_ms));
  end loop;

  new.items := snapshot;
  new.estimate_once_sen := once_sen;
  new.estimate_monthly_sen := monthly_sen;
  new.estimate_yearly_sen := yearly_sen;
  if first_type is not null then
    new.service_type := first_type;
    new.budget_range := case
      when once_sen > 0 then 'RM ' || to_char(once_sen / 100, 'FM999,999,999') || '+'
      when monthly_sen > 0 then 'RM ' || to_char(monthly_sen / 100, 'FM999,999,999') || '+/mo'
      else 'RM ' || to_char(yearly_sen / 100, 'FM999,999,999') || '+/yr'
    end;
  end if;
  return new;
end;
$$;

revoke execute on function public.so_price_custom_request() from public, anon, authenticated;

create trigger so_custom_requests_price
  before insert or update on public.so_custom_requests
  for each row execute function public.so_price_custom_request();
