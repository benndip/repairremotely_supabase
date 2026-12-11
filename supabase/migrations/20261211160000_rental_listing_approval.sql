-- A laptop stays off Borrow a laptop until an admin approves the owner and a trustee.
-- Identity details live in their own table so a public rental row never includes them.

create type public.rental_review_status as enum ('pending', 'approved', 'rejected');

create table public.rental_verifications (
  id uuid primary key default gen_random_uuid(),
  laptop_id uuid not null unique references public.laptops_for_rent (id) on delete cascade,
  user_id uuid not null references public.users (id) on delete cascade,
  owner_full_name text not null,
  owner_phone text not null,
  owner_address text not null,
  owner_location text not null,
  owner_id_number text not null,
  owner_face_path text not null,
  owner_id_path text not null,
  owner_id_clear_path text not null,
  trustee_full_name text not null,
  trustee_phone text not null,
  trustee_address text not null,
  trustee_location text not null,
  trustee_id_number text not null,
  trustee_face_path text not null,
  trustee_id_path text not null,
  trustee_id_clear_path text not null,
  status public.rental_review_status not null default 'pending',
  reviewed_at timestamptz,
  reviewed_by uuid references public.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint rental_verifications_owner_name_len check (char_length(btrim(owner_full_name)) >= 2),
  constraint rental_verifications_owner_phone_len check (char_length(regexp_replace(owner_phone, '\D', '', 'g')) >= 8),
  constraint rental_verifications_owner_address_len check (char_length(btrim(owner_address)) >= 5),
  constraint rental_verifications_owner_location_len check (char_length(btrim(owner_location)) >= 2),
  constraint rental_verifications_owner_id_len check (char_length(btrim(owner_id_number)) >= 4),
  constraint rental_verifications_trustee_name_len check (char_length(btrim(trustee_full_name)) >= 2),
  constraint rental_verifications_trustee_phone_len check (char_length(regexp_replace(trustee_phone, '\D', '', 'g')) >= 8),
  constraint rental_verifications_trustee_address_len check (char_length(btrim(trustee_address)) >= 5),
  constraint rental_verifications_trustee_location_len check (char_length(btrim(trustee_location)) >= 2),
  constraint rental_verifications_trustee_id_len check (char_length(btrim(trustee_id_number)) >= 4),
  constraint rental_verifications_owner_face_len check (char_length(btrim(owner_face_path)) > 0),
  constraint rental_verifications_owner_id_path_len check (char_length(btrim(owner_id_path)) > 0),
  constraint rental_verifications_owner_id_clear_len check (char_length(btrim(owner_id_clear_path)) > 0),
  constraint rental_verifications_trustee_face_len check (char_length(btrim(trustee_face_path)) > 0),
  constraint rental_verifications_trustee_id_path_len check (char_length(btrim(trustee_id_path)) > 0),
  constraint rental_verifications_trustee_id_clear_len check (char_length(btrim(trustee_id_clear_path)) > 0)
);

comment on table public.rental_verifications is
  'Private owner and trustee identity for a rental listing. Readable by the owner and staff only.';

create index rental_verifications_status_idx on public.rental_verifications (status, created_at);

create trigger rental_verifications_set_updated_at
before update on public.rental_verifications
for each row execute function public.set_updated_at();

-- Listings that have not been approved must not stay on the public borrow list.
update public.laptops_for_rent
set is_available = false
where is_available = true;

create or replace function public.guard_rental_availability()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    if not public.is_staff() then
      new.is_available := false;
    end if;
    return new;
  end if;

  if new.is_available is distinct from old.is_available and not public.is_staff() then
    raise exception 'rental_needs_approval' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger laptops_for_rent_guard_availability
before insert or update of is_available on public.laptops_for_rent
for each row execute function public.guard_rental_availability();

alter table public.rental_verifications enable row level security;

revoke all on table public.rental_verifications from public, anon, authenticated;
grant select, insert on table public.rental_verifications to authenticated;

create policy "Owners and staff can read rental verification"
  on public.rental_verifications for select
  to authenticated
  using (user_id = auth.uid() or public.is_staff());

create policy "Owners can submit rental verification"
  on public.rental_verifications for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1
      from public.laptops_for_rent l
      where l.id = laptop_id and l.user_id = auth.uid()
    )
  );

create or replace function public.list_pending_rentals()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  return coalesce((
    select jsonb_agg(to_jsonb(x) order by x.created_at)
    from (
      select
        v.id,
        v.laptop_id,
        v.created_at,
        v.owner_full_name,
        v.owner_phone,
        v.owner_address,
        v.owner_location,
        v.owner_id_number,
        v.owner_face_path,
        v.owner_id_path,
        v.owner_id_clear_path,
        v.trustee_full_name,
        v.trustee_phone,
        v.trustee_address,
        v.trustee_location,
        v.trustee_id_number,
        v.trustee_face_path,
        v.trustee_id_path,
        v.trustee_id_clear_path,
        l.brand,
        l.model,
        l.weekly_rate,
        l.location as pickup_town,
        l.ram,
        l.storage,
        l.processor,
        l.operating_system
      from public.rental_verifications v
      join public.laptops_for_rent l on l.id = v.laptop_id
      where v.status = 'pending'
    ) x
  ), '[]'::jsonb);
end;
$$;

create or replace function public.review_rental_listing(target_id uuid, decision text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if decision not in ('approved', 'rejected') then
    raise exception 'bad_decision' using errcode = 'P0001';
  end if;

  update public.rental_verifications
  set
    status = decision::public.rental_review_status,
    reviewed_at = now(),
    reviewed_by = auth.uid()
  where laptop_id = target_id
    and status = 'pending';

  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;

  update public.laptops_for_rent
  set is_available = (decision = 'approved')
  where id = target_id;
end;
$$;

revoke all on function public.list_pending_rentals() from public, anon, authenticated;
grant execute on function public.list_pending_rentals() to authenticated;

revoke all on function public.review_rental_listing(uuid, text) from public, anon, authenticated;
grant execute on function public.review_rental_listing(uuid, text) to authenticated;

revoke all on function public.guard_rental_availability() from public, anon, authenticated;

notify pgrst, 'reload schema';
