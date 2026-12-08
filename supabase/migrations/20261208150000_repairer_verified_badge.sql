-- A public verified badge, chosen by an admin after a repairer is approved.
-- Approval still controls who appears in the directory. Verification is separate.

alter table public.repairer_profiles
  add column verified boolean not null default false;

comment on column public.repairer_profiles.verified is
  'Public badge on Available Repairers. Only staff can change it, and only while the repairer is approved.';

-- Return type changes, so the function has to be replaced outright.
drop function public.list_repairers();

create function public.list_repairers()
returns table (
  id uuid,
  first_name text,
  last_name text,
  avatar_url text,
  joined_at timestamptz,
  years_experience integer,
  city text,
  specialty text,
  rating numeric,
  rating_count integer,
  verified boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select
    u.id,
    u.first_name,
    u.last_name,
    u.avatar_url,
    u.created_at,
    p.years_experience,
    p.city,
    p.specialty,
    (
      select round(avg(r.stars)::numeric, 1)
      from public.repairer_reviews r
      where r.repairer_id = u.id
    ) as rating,
    (
      select count(*)::integer
      from public.repairer_reviews r
      where r.repairer_id = u.id
    ) as rating_count,
    p.verified
  from public.users u
  join public.repairer_profiles p on p.user_id = u.id
  where p.status = 'approved'
  order by rating desc nulls last, p.years_experience desc, u.created_at asc;
$$;

create or replace function public.review_repairer(target_id uuid, decision text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'Only admins can review repairers';
  end if;
  if decision not in ('approved', 'rejected') then
    raise exception 'Decision must be approved or rejected';
  end if;

  update public.repairer_profiles
  set status = decision::public.repairer_application_status,
      reviewed_at = now(),
      reviewed_by = auth.uid(),
      verified = case when decision = 'approved' then verified else false end
  where user_id = target_id;

  if not found then
    raise exception 'No repairer application';
  end if;

  if decision = 'approved' then
    update public.users
    set role = 'repairer'
    where id = target_id
      and role = 'user';
  else
    update public.users
    set role = 'user'
    where id = target_id
      and role = 'repairer';
  end if;
end;
$$;

create or replace function public.list_approved_repairers()
returns table (
  user_id uuid,
  first_name text,
  last_name text,
  city text,
  specialty text,
  verified boolean
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'Only admins can review repairers';
  end if;

  return query
  select
    u.id,
    u.first_name,
    u.last_name,
    p.city,
    p.specialty,
    p.verified
  from public.repairer_profiles p
  join public.users u on u.id = p.user_id
  where p.status = 'approved'
  order by u.first_name asc nulls last, u.last_name asc nulls last;
end;
$$;

create or replace function public.set_repairer_verified(target_id uuid, is_verified boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'Only admins can review repairers';
  end if;

  update public.repairer_profiles
  set verified = coalesce(is_verified, false)
  where user_id = target_id
    and status = 'approved';

  if not found then
    raise exception 'Only an approved repairer can be verified';
  end if;
end;
$$;

revoke all on function public.list_repairers() from public, anon, authenticated;
grant execute on function public.list_repairers() to anon, authenticated;

revoke all on function public.list_approved_repairers() from public, anon, authenticated;
grant execute on function public.list_approved_repairers() to authenticated;

revoke all on function public.set_repairer_verified(uuid, boolean) from public, anon, authenticated;
grant execute on function public.set_repairer_verified(uuid, boolean) to authenticated;
