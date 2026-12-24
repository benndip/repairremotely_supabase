-- Staff settings changes are audited. Staff sign-in and sign-out are recorded.

create table public.staff_security_events (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.users (id) on delete set null,
  event text not null check (event in ('login', 'logout')),
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index staff_security_events_created_idx
  on public.staff_security_events (created_at desc);

alter table public.staff_security_events enable row level security;

revoke all on table public.staff_security_events from public, anon, authenticated;
grant select on table public.staff_security_events to authenticated;
grant select, insert, update, delete on table public.staff_security_events to service_role;

create policy "Staff can read security events"
  on public.staff_security_events for select
  to authenticated
  using ((select public.is_staff()));

create or replace function public.record_staff_security_event(
  p_event text,
  p_detail jsonb default '{}'::jsonb
)
returns public.staff_security_events
language plpgsql
security definer
set search_path = public
as $$
declare
  item public.staff_security_events;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = 'P0001';
  end if;
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_event not in ('login', 'logout') then
    raise exception 'bad_security_event' using errcode = 'P0001';
  end if;

  insert into public.staff_security_events (actor_id, event, detail)
  values (auth.uid(), p_event, coalesce(p_detail, '{}'::jsonb))
  returning * into item;

  return item;
end;
$$;

create or replace function public.update_platform_commission_percent(p_percent numeric)
returns public.platform_settings
language plpgsql
security definer
set search_path = public
as $$
declare
  settings public.platform_settings;
  previous numeric;
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_percent < 0 or p_percent > 100 then
    raise exception 'bad_percent' using errcode = 'P0001';
  end if;

  select commission_percent into previous from public.platform_settings where id = 1;

  update public.platform_settings
  set commission_percent = p_percent, updated_at = now(), updated_by = auth.uid()
  where id = 1
  returning * into settings;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'settings_changed',
    'platform_settings',
    '1',
    jsonb_build_object(
      'reason', 'Commission percent updated',
      'before', jsonb_build_object('commission_percent', previous),
      'after', jsonb_build_object('commission_percent', settings.commission_percent)
    )
  );

  return settings;
end;
$$;

create or replace function public.admin_update_platform_settings(
  p_commission_percent numeric,
  p_gateway_fee_percent numeric,
  p_min_withdrawal_xaf integer,
  p_max_withdrawal_xaf integer,
  p_payout_balance_warning_xaf integer,
  p_reason text
)
returns public.platform_settings
language plpgsql
security definer
set search_path = public
as $$
declare
  settings public.platform_settings;
  previous public.platform_settings;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_commission_percent < 0 or p_commission_percent > 100
     or p_gateway_fee_percent < 0 or p_gateway_fee_percent > 100 then
    raise exception 'bad_percent' using errcode = 'P0001';
  end if;
  if p_min_withdrawal_xaf < 100 or p_max_withdrawal_xaf < p_min_withdrawal_xaf then
    raise exception 'bad_withdrawal_limits' using errcode = 'P0001';
  end if;
  if p_payout_balance_warning_xaf < 0 then
    raise exception 'bad_payout_warning' using errcode = 'P0001';
  end if;

  select * into previous from public.platform_settings where id = 1;

  update public.platform_settings
  set commission_percent = p_commission_percent,
      gateway_fee_percent = p_gateway_fee_percent,
      min_withdrawal_xaf = p_min_withdrawal_xaf,
      max_withdrawal_xaf = p_max_withdrawal_xaf,
      payout_balance_warning_xaf = p_payout_balance_warning_xaf,
      updated_at = now(),
      updated_by = auth.uid()
  where id = 1
  returning * into settings;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'settings_changed',
    'platform_settings',
    '1',
    jsonb_build_object(
      'reason', clean_reason,
      'before', jsonb_build_object(
        'commission_percent', previous.commission_percent,
        'gateway_fee_percent', previous.gateway_fee_percent,
        'min_withdrawal_xaf', previous.min_withdrawal_xaf,
        'max_withdrawal_xaf', previous.max_withdrawal_xaf,
        'payout_balance_warning_xaf', previous.payout_balance_warning_xaf
      ),
      'after', jsonb_build_object(
        'commission_percent', settings.commission_percent,
        'gateway_fee_percent', settings.gateway_fee_percent,
        'min_withdrawal_xaf', settings.min_withdrawal_xaf,
        'max_withdrawal_xaf', settings.max_withdrawal_xaf,
        'payout_balance_warning_xaf', settings.payout_balance_warning_xaf
      )
    )
  );

  return settings;
end;
$$;

revoke all on function public.record_staff_security_event(text, jsonb) from public, anon;
revoke all on function public.admin_update_platform_settings(numeric, numeric, integer, integer, integer, text) from public, anon;
grant execute on function public.record_staff_security_event(text, jsonb) to authenticated;
grant execute on function public.admin_update_platform_settings(numeric, numeric, integer, integer, integer, text) to authenticated;
