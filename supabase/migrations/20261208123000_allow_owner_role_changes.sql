-- There is no admin yet, and the privilege trigger blocks role changes even from the
-- database owner. Allow the SQL editor (no end-user JWT) to set roles. Requests from
-- the app still have a JWT, so only is_staff() can change a role there.

create or replace function public.prevent_privilege_escalation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'UPDATE' and new.role is distinct from old.role and not public.is_staff() then
    if auth.uid() is null and session_user in ('postgres', 'supabase_admin') then
      return new;
    end if;
    raise exception 'Only admins can change roles';
  end if;
  return new;
end;
$$;
