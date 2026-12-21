-- SO-M2 · 12 客户提交定制需求时由服务端补上归属代理
--
-- 背景：插入策略要求客户提交时 agent_id = so_agent_for(本人)，但客户读不到 so_agent_customers，
-- so_agent_for 也不开放给客户端，所以有归属代理的客户在 App 里无法提交需求。
-- 做法：客户本人提交且没填 agent_id 时，BEFORE INSERT 触发器按 so_agent_for 补上（RLS 的 WITH CHECK
-- 在 BEFORE 触发器之后检查，原有策略不变）。客户显式填了别的代理仍然被策略拒绝。
-- 只新增函数和触发器，没有删除类操作。

create or replace function public.so_fill_custom_request_agent()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.agent_id is null
     and new.customer_id = auth.uid()
     and new.submitted_by = auth.uid()
     and public.so_role_of(auth.uid()) = 'customer' then
    new.agent_id := public.so_agent_for(auth.uid());
  end if;
  return new;
end;
$$;

revoke execute on function public.so_fill_custom_request_agent() from public, anon, authenticated;

create trigger so_custom_requests_fill_agent
  before insert on public.so_custom_requests
  for each row execute function public.so_fill_custom_request_agent();
