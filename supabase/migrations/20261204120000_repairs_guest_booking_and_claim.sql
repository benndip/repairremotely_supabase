-- Book a repair fields, guest bookings, and claiming a guest booking after sign-in.
-- Matches the Repair Remotely app. Safe to re-run.

alter table public.repairs
  add column if not exists full_name text,
  add column if not exists phone_number text,
  add column if not exists email text,
  add column if not exists device text,
  add column if not exists problem_tags text;

alter table public.repairs
  alter column user_id drop not null;

drop policy if exists "Anyone can book a repair" on public.repairs;
create policy "Anyone can book a repair"
  on public.repairs
  for insert
  to anon, authenticated
  with check (true);

create or replace function public.claim_repair(repair_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;

  update public.repairs
  set user_id = auth.uid()
  where id = repair_id
    and user_id is null;
end;
$$;

revoke all on function public.claim_repair(uuid) from public;
revoke all on function public.claim_repair(uuid) from anon;
grant execute on function public.claim_repair(uuid) to authenticated;
