-- Staff operations for unpaid orders, repair bookings, rental bookings,
-- and a support queue customers can open from their account.

create type public.support_ticket_kind as enum ('support', 'dispute');
create type public.support_ticket_status as enum ('open', 'in_progress', 'resolved', 'closed');

create table public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users (id) on delete cascade,
  kind public.support_ticket_kind not null default 'support',
  subject text not null,
  body text not null,
  status public.support_ticket_status not null default 'open',
  purchase_id uuid references public.user_bought_laptops (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint support_tickets_subject_len check (char_length(btrim(subject)) between 3 and 120),
  constraint support_tickets_body_len check (char_length(btrim(body)) between 8 and 4000)
);

create table public.support_ticket_notes (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.support_tickets (id) on delete cascade,
  author_id uuid references public.users (id) on delete set null,
  body text not null,
  internal boolean not null default true,
  created_at timestamptz not null default now(),
  constraint support_ticket_notes_body_len check (char_length(btrim(body)) between 2 and 4000)
);

create index support_tickets_user_id_idx on public.support_tickets (user_id);
create index support_tickets_status_created_idx on public.support_tickets (status, created_at desc);
create index support_tickets_purchase_id_idx on public.support_tickets (purchase_id);
create index support_ticket_notes_ticket_id_idx on public.support_ticket_notes (ticket_id, created_at);

create trigger support_tickets_set_updated_at
before update on public.support_tickets
for each row execute function public.set_updated_at();

alter table public.support_tickets enable row level security;
alter table public.support_ticket_notes enable row level security;

revoke all on table public.support_tickets from public, anon, authenticated;
revoke all on table public.support_ticket_notes from public, anon, authenticated;
grant select on table public.support_tickets to authenticated;
grant select on table public.support_ticket_notes to authenticated;

create policy "Owners and staff can read support tickets"
  on public.support_tickets for select
  to authenticated
  using (user_id = auth.uid() or public.is_staff());

create policy "Owners see public notes; staff see every note"
  on public.support_ticket_notes for select
  to authenticated
  using (
    public.is_staff()
    or (
      internal = false
      and exists (
        select 1 from public.support_tickets t
        where t.id = ticket_id and t.user_id = auth.uid()
      )
    )
  );

create or replace function public.open_support_ticket(
  p_kind text,
  p_subject text,
  p_body text,
  p_order_ref text default null
)
returns public.support_tickets
language plpgsql
security definer
set search_path = public
as $$
declare
  ticket public.support_tickets;
  purchase public.user_bought_laptops;
  clean_subject text := btrim(coalesce(p_subject, ''));
  clean_body text := btrim(coalesce(p_body, ''));
  clean_ref text := btrim(coalesce(p_order_ref, ''));
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = 'P0001';
  end if;
  if p_kind not in ('support', 'dispute') then
    raise exception 'bad_ticket_kind' using errcode = 'P0001';
  end if;
  if char_length(clean_subject) < 3 or char_length(clean_body) < 8 then
    raise exception 'ticket_too_short' using errcode = 'P0001';
  end if;

  if clean_ref <> '' then
    select * into purchase
    from public.user_bought_laptops
    where order_ref = clean_ref and user_id = auth.uid();
    if not found then
      raise exception 'order_not_found' using errcode = 'P0001';
    end if;
  end if;

  insert into public.support_tickets (user_id, kind, subject, body, purchase_id)
  values (
    auth.uid(),
    p_kind::public.support_ticket_kind,
    clean_subject,
    clean_body,
    purchase.id
  )
  returning * into ticket;

  return ticket;
end;
$$;

create or replace function public.admin_set_support_status(
  p_ticket_id uuid,
  p_status text,
  p_reason text
)
returns public.support_tickets
language plpgsql
security definer
set search_path = public
as $$
declare
  ticket public.support_tickets;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_status not in ('open', 'in_progress', 'resolved', 'closed') then
    raise exception 'bad_ticket_status' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  update public.support_tickets
  set status = p_status::public.support_ticket_status
  where id = p_ticket_id
  returning * into ticket;

  if not found then
    raise exception 'ticket_not_found' using errcode = 'P0001';
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'support_status_changed',
    'support_tickets',
    p_ticket_id::text,
    jsonb_build_object('status', p_status, 'reason', clean_reason)
  );

  return ticket;
end;
$$;

create or replace function public.admin_add_support_note(
  p_ticket_id uuid,
  p_body text,
  p_internal boolean default true
)
returns public.support_ticket_notes
language plpgsql
security definer
set search_path = public
as $$
declare
  note public.support_ticket_notes;
  clean_body text := btrim(coalesce(p_body, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_body) < 2 then
    raise exception 'note_too_short' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.support_tickets where id = p_ticket_id) then
    raise exception 'ticket_not_found' using errcode = 'P0001';
  end if;

  insert into public.support_ticket_notes (ticket_id, author_id, body, internal)
  values (p_ticket_id, auth.uid(), clean_body, coalesce(p_internal, true))
  returning * into note;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'support_note_added',
    'support_tickets',
    p_ticket_id::text,
    jsonb_build_object('internal', note.internal)
  );

  return note;
end;
$$;

create or replace function public.admin_cancel_order(
  p_purchase_id uuid,
  p_reason text
)
returns public.user_bought_laptops
language plpgsql
security definer
set search_path = public
as $$
declare
  purchase public.user_bought_laptops;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  perform public._begin_purchase_mutation();

  select * into purchase
  from public.user_bought_laptops
  where id = p_purchase_id
  for update;

  if not found then
    raise exception 'purchase_not_found' using errcode = 'P0001';
  end if;
  if purchase.status not in ('pending', 'awaiting_payment') then
    raise exception 'order_cannot_cancel' using errcode = 'P0001';
  end if;

  update public.user_bought_laptops
  set
    status = 'cancelled',
    cancel_reason = clean_reason,
    cancelled_at = now()
  where id = p_purchase_id
  returning * into purchase;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'order_cancelled',
    'user_bought_laptops',
    p_purchase_id::text,
    jsonb_build_object('reason', clean_reason, 'order_ref', purchase.order_ref)
  );

  return purchase;
end;
$$;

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
  if p_status not in ('open', 'assigned', 'in_progress', 'completed', 'cancelled') then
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
    (repair.status = 'open' and p_status in ('assigned', 'in_progress', 'cancelled'))
    or (repair.status = 'assigned' and p_status in ('in_progress', 'cancelled'))
    or (repair.status = 'in_progress' and p_status in ('completed', 'cancelled'));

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

create or replace function public.admin_set_rental_booking_status(
  p_booking_id uuid,
  p_status text,
  p_reason text
)
returns public.user_rented_laptops
language plpgsql
security definer
set search_path = public
as $$
declare
  booking public.user_rented_laptops;
  clean_reason text := btrim(coalesce(p_reason, ''));
  allowed boolean := false;
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_status not in ('pending', 'active', 'completed', 'cancelled') then
    raise exception 'bad_rental_status' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  select * into booking from public.user_rented_laptops where id = p_booking_id for update;
  if not found then
    raise exception 'rental_booking_not_found' using errcode = 'P0001';
  end if;

  allowed :=
    (booking.status = 'pending' and p_status in ('active', 'cancelled'))
    or (booking.status = 'active' and p_status in ('completed', 'cancelled'));

  if not allowed then
    raise exception 'bad_rental_transition' using errcode = 'P0001';
  end if;

  update public.user_rented_laptops
  set status = p_status::public.rental_status
  where id = p_booking_id
  returning * into booking;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'rental_booking_changed',
    'user_rented_laptops',
    p_booking_id::text,
    jsonb_build_object('status', p_status, 'reason', clean_reason)
  );

  return booking;
end;
$$;

revoke all on function public.open_support_ticket(text, text, text, text) from public, anon;
revoke all on function public.admin_set_support_status(uuid, text, text) from public, anon;
revoke all on function public.admin_add_support_note(uuid, text, boolean) from public, anon;
revoke all on function public.admin_cancel_order(uuid, text) from public, anon;
revoke all on function public.admin_set_repair_status(uuid, text, text) from public, anon;
revoke all on function public.admin_set_rental_booking_status(uuid, text, text) from public, anon;

grant execute on function public.open_support_ticket(text, text, text, text) to authenticated;
grant execute on function public.admin_set_support_status(uuid, text, text) to authenticated;
grant execute on function public.admin_add_support_note(uuid, text, boolean) to authenticated;
grant execute on function public.admin_cancel_order(uuid, text) to authenticated;
grant execute on function public.admin_set_repair_status(uuid, text, text) to authenticated;
grant execute on function public.admin_set_rental_booking_status(uuid, text, text) to authenticated;
