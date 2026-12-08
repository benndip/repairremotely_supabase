-- Fuller repairer applications: contact details and private verification photos.
-- list_repairers() does not return these columns, so customers never see them.

alter table public.repairer_profiles
  add column if not exists full_name text,
  add column if not exists address text,
  add column if not exists phone_number text,
  add column if not exists email text,
  add column if not exists about text,
  add column if not exists notes text,
  add column if not exists portrait_path text,
  add column if not exists id_front_path text,
  add column if not exists id_back_path text,
  add column if not exists shop_photo_path text;

comment on column public.repairer_profiles.portrait_path is 'Private KYC object key. Not shown to customers.';
comment on column public.repairer_profiles.id_front_path is 'Private KYC object key. Not shown to customers.';
comment on column public.repairer_profiles.id_back_path is 'Private KYC object key. Not shown to customers.';
comment on column public.repairer_profiles.shop_photo_path is 'Private KYC object key. Not shown to customers.';

drop function if exists public.apply_as_repairer(integer, text, text);

create function public.apply_as_repairer(
  years_experience integer,
  full_name text,
  address text,
  phone_number text,
  email text,
  about text,
  notes text,
  portrait_path text,
  id_front_path text,
  id_back_path text,
  shop_photo_path text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  digits text;
begin
  if uid is null then
    raise exception 'Not signed in';
  end if;
  if exists (
    select 1 from public.repairer_profiles p
    where p.user_id = uid and p.status = 'approved'
  ) then
    raise exception 'You are already an approved repairer';
  end if;
  if years_experience is null or years_experience < 0 or years_experience > 60 then
    raise exception 'Enter years of experience between 0 and 60';
  end if;
  if char_length(trim(coalesce(full_name, ''))) < 2 then
    raise exception 'Enter your full name';
  end if;
  if char_length(trim(coalesce(address, ''))) < 5 then
    raise exception 'Enter your address';
  end if;
  digits := regexp_replace(coalesce(phone_number, ''), '\D', '', 'g');
  if char_length(digits) < 8 or char_length(digits) > 12 then
    raise exception 'Enter a valid phone number';
  end if;
  if trim(coalesce(email, '')) !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Enter a valid email';
  end if;
  if char_length(trim(coalesce(about, ''))) < 10 then
    raise exception 'Write a short note about yourself';
  end if;
  if char_length(coalesce(notes, '')) > 1000 or char_length(coalesce(about, '')) > 1000 then
    raise exception 'Keep notes under 1000 characters';
  end if;

  if portrait_path is null or portrait_path not like uid::text || '/%'
     or id_front_path is null or id_front_path not like uid::text || '/%'
     or id_back_path is null or id_back_path not like uid::text || '/%'
     or shop_photo_path is null or shop_photo_path not like uid::text || '/%'
     or portrait_path like '%..%' or id_front_path like '%..%'
     or id_back_path like '%..%' or shop_photo_path like '%..%' then
    raise exception 'Upload the photos from your account';
  end if;

  insert into public.repairer_profiles as p (
    user_id, years_experience, full_name, address, phone_number, email, about, notes,
    portrait_path, id_front_path, id_back_path, shop_photo_path, status
  )
  values (
    uid,
    years_experience,
    trim(full_name),
    trim(address),
    trim(phone_number),
    trim(email),
    trim(about),
    nullif(trim(coalesce(notes, '')), ''),
    portrait_path,
    id_front_path,
    id_back_path,
    shop_photo_path,
    'pending'
  )
  on conflict (user_id) do update
    set years_experience = excluded.years_experience,
        full_name = excluded.full_name,
        address = excluded.address,
        phone_number = excluded.phone_number,
        email = excluded.email,
        about = excluded.about,
        notes = excluded.notes,
        portrait_path = excluded.portrait_path,
        id_front_path = excluded.id_front_path,
        id_back_path = excluded.id_back_path,
        shop_photo_path = excluded.shop_photo_path,
        status = 'pending',
        reviewed_at = null,
        reviewed_by = null
  where p.status <> 'approved';
end;
$$;

drop function if exists public.list_repairer_applications();

create function public.list_repairer_applications()
returns table (
  user_id uuid,
  first_name text,
  last_name text,
  email text,
  phone_number text,
  years_experience integer,
  city text,
  specialty text,
  status text,
  created_at timestamptz,
  full_name text,
  address text,
  about text,
  notes text,
  portrait_path text,
  id_front_path text,
  id_back_path text,
  shop_photo_path text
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
    coalesce(p.email, u.email),
    coalesce(p.phone_number, u.phone_number),
    p.years_experience,
    p.city,
    p.specialty,
    p.status::text,
    p.created_at,
    p.full_name,
    p.address,
    p.about,
    p.notes,
    p.portrait_path,
    p.id_front_path,
    p.id_back_path,
    p.shop_photo_path
  from public.repairer_profiles p
  join public.users u on u.id = p.user_id
  where p.status = 'pending'
  order by p.created_at asc;
end;
$$;

revoke all on function public.apply_as_repairer(integer, text, text, text, text, text, text, text, text, text, text) from public;
revoke all on function public.list_repairer_applications() from public;
grant execute on function public.apply_as_repairer(integer, text, text, text, text, text, text, text, text, text, text) to authenticated;
grant execute on function public.list_repairer_applications() to authenticated;
