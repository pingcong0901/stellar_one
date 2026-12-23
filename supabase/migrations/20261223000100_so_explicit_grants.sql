-- 显式授权：线上项目新建的表、序列、函数不会自动授给 anon / authenticated / service_role
-- （默认只给 TRUNCATE/REFERENCES/TRIGGER），之前的迁移依赖旧的「默认全授权、再 revoke 收口」，
-- 导致线上 App 和 Edge Function 读写 so_ 表都报 permission denied。
-- 本迁移只做 grant，补上之前迁移原本意图的最终权限（由本地「旧默认授权」与「线上默认授权」两种环境
-- 执行全部迁移后的权限差异生成）；行级访问仍由各表 RLS 策略控制。无删除类操作。
-- 以后新建 so_ 表、序列、函数：必须在迁移里显式 grant。

-- 表
grant select, insert, update, delete on public.so_addresses to authenticated, service_role;
grant select, insert, update, delete on public.so_agent_commission_balances to authenticated, service_role;
grant select, insert, update, delete on public.so_agent_customers to authenticated, service_role;
grant select, insert, update, delete on public.so_agent_profiles to authenticated, service_role;
grant select on public.so_ai_consultations to authenticated;
grant select, insert, update, delete on public.so_ai_consultations to service_role;
grant select on public.so_ai_messages to authenticated;
grant select, insert, update, delete on public.so_ai_messages to service_role;
grant select, insert, update, delete on public.so_approvals to authenticated, service_role;
grant select on public.so_banners to anon;
grant select, insert, update, delete on public.so_banners to authenticated, service_role;
grant select, insert, update, delete on public.so_cart_items to authenticated, service_role;
grant select, insert, update, delete on public.so_commissions to service_role;
grant select, update on public.so_commissions to authenticated;
grant select on public.so_custom_feature_groups to anon;
grant select, insert, update, delete on public.so_custom_feature_groups to authenticated, service_role;
grant select on public.so_custom_features to anon;
grant select, insert, update, delete on public.so_custom_features to authenticated, service_role;
grant select, insert, update, delete on public.so_custom_requests to authenticated, service_role;
grant select, insert, update, delete on public.so_favorites to authenticated, service_role;
grant select, insert, update, delete on public.so_invoices to service_role;
grant select, update on public.so_invoices to authenticated;
grant select, insert, update, delete on public.so_leads to authenticated, service_role;
grant select, insert, update, delete on public.so_notifications to authenticated, service_role;
grant select on public.so_order_items to authenticated;
grant select, insert, update, delete on public.so_order_items to service_role;
grant select, insert, update, delete on public.so_orders to service_role;
grant select, update on public.so_orders to authenticated;
grant select on public.so_product_categories to anon;
grant select, insert, update, delete on public.so_product_categories to authenticated, service_role;
grant select, insert, update, delete on public.so_product_commissions to authenticated, service_role;
grant select on public.so_products to anon;
grant select, insert, update, delete on public.so_products to authenticated, service_role;
grant select, insert, update, delete on public.so_profiles to authenticated, service_role;
grant select, insert, update, delete on public.so_project_milestones to authenticated, service_role;
grant select, insert, update, delete on public.so_projects to authenticated, service_role;
grant select, insert, update, delete on public.so_quotations to authenticated, service_role;
grant select, insert, update, delete on public.so_rate_limits to service_role;
grant select, insert, update, delete on public.so_stripe_events to service_role;

-- 序列
grant usage, select on sequence public.so_ai_messages_id_seq to anon, authenticated, service_role;
grant usage, select on sequence public.so_invoice_seq to service_role;

-- 函数
grant execute on function public.so_agent_for(uuid) to service_role;
grant execute on function public.so_custom_request_insert_ok(uuid,uuid,uuid,text) to service_role;
grant execute on function public.so_fill_custom_request_agent() to service_role;
grant execute on function public.so_guard_commission_update() to anon, authenticated, service_role;
grant execute on function public.so_guard_invoice_update() to anon, authenticated, service_role;
grant execute on function public.so_guard_notification_update() to anon, authenticated, service_role;
grant execute on function public.so_guard_order_update() to anon, authenticated, service_role;
grant execute on function public.so_guard_profile_update() to anon, authenticated, service_role;
grant execute on function public.so_handle_new_user() to service_role;
grant execute on function public.so_is_admin() to anon, service_role;
grant execute on function public.so_is_agent() to service_role;
grant execute on function public.so_is_agent_of(uuid) to service_role;
grant execute on function public.so_is_service() to anon, authenticated, service_role;
grant execute on function public.so_price_custom_request() to service_role;
grant execute on function public.so_role_of(uuid) to service_role;
grant execute on function public.so_touch_updated_at() to anon, authenticated, service_role;
