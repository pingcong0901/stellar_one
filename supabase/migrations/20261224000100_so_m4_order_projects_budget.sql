-- SO-M4：
-- 1) 订单首次付款成功（全款 paid / 订金 partially_paid）后，按订单明细每一行自动建一个项目，
--    客户在「项目」页（全部 / 进行中）和首页进度卡里就能看到；附带 5 个阶段里程碑。
-- 2) 定制需求增加预算区间（最低–最高，单位 sen）。
-- 只新增函数、触发器和列，无删除类操作。

-- 1) 付款后自动建项目 ---------------------------------------------------------
create or replace function public.so_create_projects_for_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item record;
  v_project uuid;
  v_today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
begin
  -- 只处理首期款（全款或 50% 订金）；里程碑尾款属于已有项目
  if new.payment_stage not in ('full', 'deposit_50') then
    return new;
  end if;

  for v_item in
    select i.id, i.sku, i.line_total_sen,
           coalesce(nullif(i.name_snapshot ->> 'zh', ''), i.name_snapshot ->> 'en', i.sku) as name
    from public.so_order_items i
    where i.order_id = new.id
    order by i.created_at, i.id
  loop
    -- 幂等：同一订单同一商品只建一次
    if exists (select 1 from public.so_projects p where p.order_id = new.id and p.name = left(v_item.name, 200)) then
      continue;
    end if;

    insert into public.so_projects (name, customer_id, agent_id, order_id, contract_total_sen,
                                    stage, progress, status, start_date)
    values (left(v_item.name, 200), new.user_id, new.agent_id, new.id, v_item.line_total_sen,
            'discovery', 0, 'in_progress', v_today)
    returning id into v_project;

    insert into public.so_project_milestones (project_id, stage, title_zh, title_en, title_ms, status, rank)
    values
      (v_project, 'discovery',   '需求分析', 'Discovery',   'Penemuan',    'in_progress', 1),
      (v_project, 'design',      '设计',     'Design',      'Reka bentuk', 'pending',     2),
      (v_project, 'development', '开发',     'Development', 'Pembangunan', 'pending',     3),
      (v_project, 'testing',     '测试',     'Testing',     'Pengujian',   'pending',     4),
      (v_project, 'launch',      '上线',     'Launch',      'Pelancaran',  'pending',     5);
  end loop;
  return new;
end;
$$;

create trigger so_orders_create_projects
  after update of status on public.so_orders
  for each row
  when (new.status in ('paid', 'partially_paid') and old.status not in ('paid', 'partially_paid'))
  execute function public.so_create_projects_for_order();

grant execute on function public.so_create_projects_for_order() to service_role;

-- 2) 定制需求预算区间 ---------------------------------------------------------
alter table public.so_custom_requests
  add column budget_min_sen bigint check (budget_min_sen >= 0),
  add column budget_max_sen bigint check (budget_max_sen >= 0),
  add constraint so_custom_requests_budget_order check (
    budget_min_sen is null or budget_max_sen is null or budget_min_sen <= budget_max_sen
  );
