-- SO-M1 · 10 删除账号（Apple 5.1.1(v) / Google Play）与权限收口
--
-- 流程（M2 的 delete-account Edge Function 调用，service_role）：
--   1. select public.so_prepare_account_deletion(<uid>);   -- 清理个人数据、脱敏、阻止有未结佣金的代理直接删除
--   2. auth.admin.deleteUser(<uid>)                         -- 删除 auth.users，so_profiles 级联删除
-- 结果：购物车/收藏/地址/AI 会话/通知随 profile 级联删除；订单、发票、项目、需求等财务与业务记录保留，
--       user_id / customer_id 置空（不再关联到个人）。

create or replace function public.so_prepare_account_deletion(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_open_orders int;
begin
  if not exists (select 1 from public.so_profiles where id = p_user) then
    raise exception 'unknown_user' using errcode = 'P0001';
  end if;
  -- 代理还有未结清佣金：须先由财务结算或冲回
  if exists (select 1 from public.so_commissions where agent_id = p_user and status in ('pending', 'available', 'approved')) then
    raise exception 'agent_has_unsettled_commissions' using errcode = 'P0001';
  end if;

  select count(*) into v_open_orders from public.so_orders where user_id = p_user and status = 'pending_payment';
  update public.so_orders set status = 'cancelled' where user_id = p_user and status = 'pending_payment';

  delete from public.so_cart_items where user_id = p_user;
  delete from public.so_favorites where user_id = p_user;
  delete from public.so_addresses where user_id = p_user;
  delete from public.so_ai_consultations where user_id = p_user;   -- 消息级联删除
  delete from public.so_notifications where recipient_id = p_user;
  update public.so_agent_profiles set status = 'terminated' where agent_id = p_user;

  update public.so_profiles set
    full_name = null, phone = null, avatar_url = null, deleted_at = now()
  where id = p_user;

  return jsonb_build_object('user_id', p_user, 'cancelled_pending_orders', v_open_orders);
end;
$$;

revoke execute on function public.so_prepare_account_deletion(uuid) from public, anon, authenticated;
grant execute on function public.so_prepare_account_deletion(uuid) to service_role;

-- 内部辅助函数不对客户端开放 RPC（策略里用到的 so_is_admin / so_is_agent / so_is_agent_of /
-- so_custom_request_insert_ok 需要保留给 authenticated）
revoke execute on function public.so_role_of(uuid), public.so_agent_for(uuid), public.so_handle_new_user()
  from public, anon, authenticated;
-- so_is_admin 要留给 anon：商品/分类/广告位的公开读策略里用到
revoke execute on function public.so_is_agent(), public.so_is_agent_of(uuid),
  public.so_custom_request_insert_ok(uuid, uuid, uuid, text) from public, anon;
grant execute on function public.so_is_admin(), public.so_is_agent(), public.so_is_agent_of(uuid),
  public.so_custom_request_insert_ok(uuid, uuid, uuid, text) to authenticated;
