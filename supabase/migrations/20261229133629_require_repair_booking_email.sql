-- Every new repair booking needs a customer email, and the agency inbox is
-- notified once. Older rows may still have a blank email.

alter table public.repairs
  add column if not exists agency_notified_at timestamptz;

create or replace function public.require_repair_booking_email()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.email := nullif(trim(coalesce(new.email, '')), '');
  if new.email is null or new.email !~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'email_required' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public.require_repair_booking_email() from public, anon, authenticated;

drop trigger if exists repairs_require_booking_email on public.repairs;
create trigger repairs_require_booking_email
before insert on public.repairs
for each row execute function public.require_repair_booking_email();

-- Only the notify function (service role) records that the agency was emailed.
create or replace function public.guard_repair_agency_notified()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.agency_notified_at is distinct from old.agency_notified_at then
    if current_user in ('postgres', 'supabase_admin', 'service_role')
       or session_user in ('postgres', 'supabase_admin') then
      return new;
    end if;
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public.guard_repair_agency_notified() from public, anon, authenticated;

drop trigger if exists repairs_guard_agency_notified on public.repairs;
create trigger repairs_guard_agency_notified
before update on public.repairs
for each row execute function public.guard_repair_agency_notified();
