-- Owner and trustee each submit a face photo, ID front, ID back, and a photo
-- of themselves holding the ID. Older reviews may not have the back photo yet.

alter table public.rental_verifications
  add column if not exists owner_id_back_path text,
  add column if not exists trustee_id_back_path text;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'rental_verifications_owner_id_back_len'
      and conrelid = 'public.rental_verifications'::regclass
  ) then
    alter table public.rental_verifications
      add constraint rental_verifications_owner_id_back_len
      check (owner_id_back_path is null or char_length(btrim(owner_id_back_path)) > 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'rental_verifications_trustee_id_back_len'
      and conrelid = 'public.rental_verifications'::regclass
  ) then
    alter table public.rental_verifications
      add constraint rental_verifications_trustee_id_back_len
      check (trustee_id_back_path is null or char_length(btrim(trustee_id_back_path)) > 0);
  end if;
end $$;

drop policy if exists "Owners can submit rental verification" on public.rental_verifications;
create policy "Owners can submit rental verification"
  on public.rental_verifications for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and owner_id_back_path is not null
    and trustee_id_back_path is not null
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
        v.owner_id_back_path,
        v.owner_id_clear_path,
        v.trustee_full_name,
        v.trustee_phone,
        v.trustee_address,
        v.trustee_location,
        v.trustee_id_number,
        v.trustee_face_path,
        v.trustee_id_path,
        v.trustee_id_back_path,
        v.trustee_id_clear_path,
        l.name,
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

revoke all on function public.list_pending_rentals() from public, anon, authenticated;
grant execute on function public.list_pending_rentals() to authenticated;

notify pgrst, 'reload schema';
