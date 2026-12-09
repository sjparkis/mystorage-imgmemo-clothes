-- auth_users_exposed 보안 취약점 수정
-- admin_stats 뷰(auth.users 참조)를 삭제하고 SECURITY DEFINER 함수로 교체

drop view if exists admin_stats;

create or replace function get_admin_stats()
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
begin
  select role into v_role
  from user_settings
  where user_id = auth.uid();

  if v_role not in ('admin', 'manager') then
    raise exception 'permission denied';
  end if;

  return (
    select json_build_object(
      'total_users',    (select count(*) from auth.users),
      'total_orgs',     (select count(*) from organizations),
      'total_storages', (select count(*) from storages),
      'total_clothes',  (select count(*) from clothes),
      'ad_free_count',  (select count(*) from subscriptions where plan = 'ad_free' and status = 'active'),
      'basic_count',    (select count(*) from subscriptions where plan = 'basic' and status = 'active'),
      'ai_voice_count', (select count(*) from subscriptions where plan = 'ai_voice' and status = 'active')
    )
  );
end;
$$;

grant execute on function get_admin_stats() to authenticated;
