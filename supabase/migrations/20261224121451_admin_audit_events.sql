-- Append-only record of staff decisions. The portal can read these rows.
-- Browsers cannot insert, update, or delete them. Triggers write them.

create table public.admin_audit_events (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.users (id) on delete set null,
  action text not null,
  target_table text not null,
  target_id text,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index admin_audit_events_created_idx
  on public.admin_audit_events (created_at desc);

comment on table public.admin_audit_events is
  'Staff actions. Written by triggers. Staff may read; nobody may change a row from the app.';

alter table public.admin_audit_events enable row level security;

revoke all on table public.admin_audit_events from public, anon, authenticated;
grant select on table public.admin_audit_events to authenticated;

create policy "Staff can read audit events"
  on public.admin_audit_events for select
  to authenticated
  using (public.is_staff());

create or replace function public.audit_staff_decision()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  action_name text := TG_ARGV[0];
  row_id text;
  payload jsonb := '{}'::jsonb;
begin
  if auth.uid() is null or not public.is_staff() then
    return new;
  end if;

  if TG_TABLE_NAME = 'user_bought_laptops' then
    if new.availability_confirmed_at is not distinct from old.availability_confirmed_at then
      return new;
    end if;
    row_id := new.id::text;
    payload := jsonb_build_object('status', new.status, 'order_ref', new.order_ref);
  elsif TG_TABLE_NAME = 'computer_inspections' then
    if new.status is not distinct from old.status then
      return new;
    end if;
    row_id := new.purchase_id::text;
    payload := jsonb_build_object('status', new.status);
  elsif TG_TABLE_NAME = 'rental_verifications' then
    if new.status is not distinct from old.status then
      return new;
    end if;
    row_id := new.laptop_id::text;
    payload := jsonb_build_object('status', new.status);
  elsif TG_TABLE_NAME = 'repairer_profiles' then
    if new.status is not distinct from old.status and new.verified is not distinct from old.verified then
      return new;
    end if;
    row_id := new.user_id::text;
    payload := jsonb_build_object('status', new.status, 'verified', new.verified);
    if new.verified is distinct from old.verified and new.status is not distinct from old.status then
      action_name := case when new.verified then 'repairer_verified' else 'repairer_unverified' end;
    end if;
  else
    return new;
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (auth.uid(), action_name, TG_TABLE_NAME, row_id, payload);

  return new;
end;
$$;

create trigger user_bought_laptops_audit
after update on public.user_bought_laptops
for each row execute function public.audit_staff_decision('purchase_confirmed');

create trigger computer_inspections_audit
after update on public.computer_inspections
for each row execute function public.audit_staff_decision('inspection_reviewed');

create trigger rental_verifications_audit
after update on public.rental_verifications
for each row execute function public.audit_staff_decision('rental_reviewed');

create trigger repairer_profiles_audit
after update on public.repairer_profiles
for each row execute function public.audit_staff_decision('repairer_reviewed');
