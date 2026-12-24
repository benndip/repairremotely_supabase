-- Staff tools for accounts, sale listings, and identity review.
-- Suspended accounts lose staff powers and cannot keep a customer session.

alter table public.users
  add column if not exists suspended_at timestamptz,
  add column if not exists suspension_reason text;

comment on column public.users.suspended_at is
  'When set, the account is suspended. Staff actions and customer sign-in are blocked.';

create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.users
    where id = auth.uid()
      and role in ('admin'::public.user_role, 'super-admin'::public.user_role)
      and suspended_at is null
  );
$$;

create or replace function public.guard_user_admin_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (
    new.suspended_at is distinct from old.suspended_at
    or new.suspension_reason is distinct from old.suspension_reason
  ) and not public.is_staff() then
    if auth.uid() is null and session_user in ('postgres', 'supabase_admin') then
      return new;
    end if;
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists users_guard_admin_fields on public.users;
create trigger users_guard_admin_fields
before update on public.users
for each row execute function public.guard_user_admin_fields();

create or replace function public.guard_kyc_review()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (
    new.status is distinct from old.status
    or new.reviewed_at is distinct from old.reviewed_at
    or new.reviewed_by is distinct from old.reviewed_by
  ) and not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists kyc_guard_review on public.kyc;
create trigger kyc_guard_review
before update on public.kyc
for each row execute function public.guard_kyc_review();

create or replace function public.admin_set_user_role(
  p_user_id uuid,
  p_role public.user_role,
  p_reason text
)
returns public.users
language plpgsql
security definer
set search_path = public
as $$
declare
  target public.users;
  caller_role public.user_role;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'cannot_change_own_role' using errcode = 'P0001';
  end if;

  select role into caller_role from public.users where id = auth.uid();

  select * into target from public.users where id = p_user_id for update;
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if target.role = 'super-admin' and caller_role is distinct from 'super-admin' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_role = 'super-admin' and caller_role is distinct from 'super-admin' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  update public.users
  set role = p_role
  where id = p_user_id
  returning * into target;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'user_role_changed',
    'users',
    p_user_id::text,
    jsonb_build_object('role', p_role, 'reason', clean_reason)
  );

  return target;
end;
$$;

create or replace function public.admin_set_user_suspension(
  p_user_id uuid,
  p_suspended boolean,
  p_reason text
)
returns public.users
language plpgsql
security definer
set search_path = public
as $$
declare
  target public.users;
  caller_role public.user_role;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'cannot_suspend_self' using errcode = 'P0001';
  end if;

  select role into caller_role from public.users where id = auth.uid();
  select * into target from public.users where id = p_user_id for update;
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if target.role in ('admin', 'super-admin') and caller_role is distinct from 'super-admin' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  update public.users
  set
    suspended_at = case when p_suspended then now() else null end,
    suspension_reason = case when p_suspended then clean_reason else null end
  where id = p_user_id
  returning * into target;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    case when p_suspended then 'user_suspended' else 'user_reactivated' end,
    'users',
    p_user_id::text,
    jsonb_build_object('reason', clean_reason)
  );

  return target;
end;
$$;

create or replace function public.admin_set_sale_availability(
  p_listing_id uuid,
  p_available boolean,
  p_reason text
)
returns public.laptops_for_sale
language plpgsql
security definer
set search_path = public
as $$
declare
  listing public.laptops_for_sale;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  update public.laptops_for_sale
  set is_available = p_available
  where id = p_listing_id
  returning * into listing;

  if not found then
    raise exception 'Listing not found';
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    case when p_available then 'listing_published' else 'listing_hidden' end,
    'laptops_for_sale',
    p_listing_id::text,
    jsonb_build_object('reason', clean_reason, 'brand', listing.brand, 'model', listing.model)
  );

  return listing;
end;
$$;

create or replace function public.admin_review_kyc(
  p_user_id uuid,
  p_decision text,
  p_reason text
)
returns public.kyc
language plpgsql
security definer
set search_path = public
as $$
declare
  row public.kyc;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_decision not in ('approved', 'rejected') then
    raise exception 'bad_decision' using errcode = 'P0001';
  end if;
  if p_decision = 'rejected' and char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  update public.kyc
  set
    status = p_decision::public.kyc_status,
    reviewed_at = now(),
    reviewed_by = auth.uid()
  where user_id = p_user_id
  returning * into row;

  if not found then
    raise exception 'kyc_not_found' using errcode = 'P0001';
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'kyc_reviewed',
    'kyc',
    p_user_id::text,
    jsonb_build_object('status', p_decision, 'reason', clean_reason)
  );

  return row;
end;
$$;

revoke all on function public.admin_set_user_role(uuid, public.user_role, text) from public, anon;
revoke all on function public.admin_set_user_suspension(uuid, boolean, text) from public, anon;
revoke all on function public.admin_set_sale_availability(uuid, boolean, text) from public, anon;
revoke all on function public.admin_review_kyc(uuid, text, text) from public, anon;

grant execute on function public.admin_set_user_role(uuid, public.user_role, text) to authenticated;
grant execute on function public.admin_set_user_suspension(uuid, boolean, text) to authenticated;
grant execute on function public.admin_set_sale_availability(uuid, boolean, text) to authenticated;
grant execute on function public.admin_review_kyc(uuid, text, text) to authenticated;
