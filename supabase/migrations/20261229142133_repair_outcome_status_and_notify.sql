-- Staff can close a repair as completed or beyond repair from open, assigned,
-- or in progress. The customer is emailed once that outcome is saved.

alter table public.repairs
  add column if not exists customer_outcome_notified_at timestamptz;

comment on column public.repairs.customer_outcome_notified_at is
  'When the customer was emailed that the repair is completed or beyond repair.';

create or replace function public.admin_set_repair_status(
  p_repair_id uuid,
  p_status text,
  p_reason text
)
returns public.repairs
language plpgsql
security definer
set search_path = public
as $$
declare
  repair public.repairs;
  clean_reason text := btrim(coalesce(p_reason, ''));
  allowed boolean := false;
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_status not in ('open', 'assigned', 'in_progress', 'completed', 'beyond_repair', 'cancelled') then
    raise exception 'bad_repair_status' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  select * into repair from public.repairs where id = p_repair_id for update;
  if not found then
    raise exception 'repair_not_found' using errcode = 'P0001';
  end if;

  allowed :=
    (repair.status = 'open' and p_status in ('assigned', 'in_progress', 'completed', 'beyond_repair', 'cancelled'))
    or (repair.status = 'assigned' and p_status in ('in_progress', 'completed', 'beyond_repair', 'cancelled'))
    or (repair.status = 'in_progress' and p_status in ('completed', 'beyond_repair', 'cancelled'));

  if not allowed then
    raise exception 'bad_repair_transition' using errcode = 'P0001';
  end if;

  update public.repairs
  set status = p_status::public.repair_status
  where id = p_repair_id
  returning * into repair;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'repair_status_changed',
    'repairs',
    p_repair_id::text,
    jsonb_build_object('status', p_status, 'reason', clean_reason)
  );

  return repair;
end;
$$;

revoke all on function public.admin_set_repair_status(uuid, text, text) from public, anon;
grant execute on function public.admin_set_repair_status(uuid, text, text) to authenticated;

-- Only the notify function (service role) records that the customer was emailed.
create or replace function public.guard_repair_customer_outcome_notified()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.customer_outcome_notified_at is distinct from old.customer_outcome_notified_at then
    if current_user in ('postgres', 'supabase_admin', 'service_role')
       or session_user in ('postgres', 'supabase_admin') then
      return new;
    end if;
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public.guard_repair_customer_outcome_notified() from public, anon, authenticated;

drop trigger if exists repairs_guard_customer_outcome_notified on public.repairs;
create trigger repairs_guard_customer_outcome_notified
before update on public.repairs
for each row execute function public.guard_repair_customer_outcome_notified();
