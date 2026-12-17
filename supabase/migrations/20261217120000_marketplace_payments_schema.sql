-- Marketplace payments, virtual wallets, inspections, and withdrawals.
-- Extends user_bought_laptops as the buy-order hub (Repair Remotely collects via Fapshi;
-- vendor balances are internal accounting only).

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------

alter type public.purchase_status add value if not exists 'awaiting_payment';
alter type public.purchase_status add value if not exists 'pending_inspection';

create type public.payment_status as enum (
  'created',
  'pending',
  'successful',
  'failed',
  'expired',
  'cancelled'
);

create type public.wallet_txn_type as enum (
  'payment_credit',
  'commission_credit',
  'pending_to_available',
  'withdrawal_reservation',
  'withdrawal_success',
  'withdrawal_failed',
  'refund',
  'adjustment'
);

create type public.wallet_txn_status as enum (
  'pending',
  'posted',
  'reversed'
);

create type public.inspection_status as enum (
  'pending_inspection',
  'approved',
  'rejected'
);

create type public.withdrawal_status as enum (
  'pending',
  'awaiting_funds',
  'processing',
  'successful',
  'failed',
  'cancelled'
);

create type public.payout_medium as enum (
  'mobile money',
  'orange money'
);

-- ---------------------------------------------------------------------------
-- Platform commission settings (configurable; snapshotted on each order)
-- ---------------------------------------------------------------------------

create table public.platform_settings (
  id int primary key default 1 check (id = 1),
  commission_percent numeric(5, 2) not null default 5.00
    check (commission_percent >= 0 and commission_percent <= 100),
  gateway_fee_percent numeric(5, 2) not null default 3.00
    check (gateway_fee_percent >= 0 and gateway_fee_percent <= 100),
  min_withdrawal_xaf integer not null default 100 check (min_withdrawal_xaf >= 100),
  max_withdrawal_xaf integer not null default 500000 check (max_withdrawal_xaf >= min_withdrawal_xaf),
  payout_balance_warning_xaf integer not null default 50000 check (payout_balance_warning_xaf >= 0),
  updated_at timestamptz not null default now(),
  updated_by uuid references public.users (id)
);

insert into public.platform_settings (id) values (1);

create table public.platform_commission_wallet (
  id int primary key default 1 check (id = 1),
  balance_xaf bigint not null default 0 check (balance_xaf >= 0),
  total_earned_xaf bigint not null default 0 check (total_earned_xaf >= 0),
  updated_at timestamptz not null default now()
);

insert into public.platform_commission_wallet (id) values (1);

-- ---------------------------------------------------------------------------
-- Extend purchase orders (user_bought_laptops)
-- ---------------------------------------------------------------------------

alter table public.user_bought_laptops
  add column if not exists vendor_id uuid references public.users (id),
  add column if not exists shop_id uuid references public.shops (id),
  add column if not exists listing_price_xaf integer,
  add column if not exists gateway_fee_xaf integer not null default 0,
  add column if not exists delivery_fee_xaf integer not null default 0,
  add column if not exists total_amount_xaf integer,
  add column if not exists commission_percent numeric(5, 2),
  add column if not exists platform_commission_xaf integer,
  add column if not exists vendor_earnings_xaf integer,
  add column if not exists delivery_mode text check (delivery_mode is null or delivery_mode in ('delivery', 'pickup')),
  add column if not exists delivery_town text,
  add column if not exists delivery_address text,
  add column if not exists delivery_landmark text,
  add column if not exists buyer_name text,
  add column if not exists buyer_phone text,
  add column if not exists buyer_email text,
  add column if not exists order_ref text,
  add column if not exists availability_confirmed_at timestamptz,
  add column if not exists availability_confirmed_by uuid references public.users (id),
  add column if not exists paid_at timestamptz,
  add column if not exists cancelled_at timestamptz,
  add column if not exists cancel_reason text;

-- Unique public-facing order reference when present
create unique index if not exists user_bought_laptops_order_ref_uidx
  on public.user_bought_laptops (order_ref)
  where order_ref is not null;

create index if not exists user_bought_laptops_status_idx
  on public.user_bought_laptops (status, created_at desc);

create index if not exists user_bought_laptops_vendor_id_idx
  on public.user_bought_laptops (vendor_id);

alter table public.user_bought_laptops
  drop constraint if exists user_bought_laptops_money_nonneg;

alter table public.user_bought_laptops
  add constraint user_bought_laptops_money_nonneg check (
    coalesce(listing_price_xaf, 0) >= 0
    and gateway_fee_xaf >= 0
    and delivery_fee_xaf >= 0
    and coalesce(total_amount_xaf, 0) >= 0
    and coalesce(platform_commission_xaf, 0) >= 0
    and coalesce(vendor_earnings_xaf, 0) >= 0
  );

alter table public.user_bought_laptops
  drop constraint if exists user_bought_laptops_split_adds_up;

alter table public.user_bought_laptops
  add constraint user_bought_laptops_split_adds_up check (
    listing_price_xaf is null
    or platform_commission_xaf is null
    or vendor_earnings_xaf is null
    or (platform_commission_xaf + vendor_earnings_xaf = listing_price_xaf)
  );

alter table public.user_bought_laptops
  drop constraint if exists user_bought_laptops_total_adds_up;

alter table public.user_bought_laptops
  add constraint user_bought_laptops_total_adds_up check (
    listing_price_xaf is null
    or total_amount_xaf is null
    or (total_amount_xaf = listing_price_xaf + gateway_fee_xaf + delivery_fee_xaf)
  );

comment on table public.user_bought_laptops is
  'Marketplace buy order. Buyer pays listing_price + gateway_fee (Fapshi) + delivery. Platform keeps commission_percent of listing_price; vendor earns the remainder (pending until inspection).';

-- ---------------------------------------------------------------------------
-- Payments (Fapshi collections)
-- ---------------------------------------------------------------------------

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  purchase_id uuid not null references public.user_bought_laptops (id) on delete restrict,
  buyer_id uuid not null references public.users (id) on delete restrict,
  amount_xaf integer not null check (amount_xaf >= 100),
  currency text not null default 'XAF' check (currency = 'XAF'),
  external_id text not null,
  fapshi_trans_id text,
  payment_method public.payment_method,
  status public.payment_status not null default 'created',
  payment_link text,
  fapshi_medium text,
  fapshi_financial_trans_id text,
  fapshi_revenue_xaf integer,
  raw_status_payload jsonb,
  initiated_at timestamptz not null default now(),
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint payments_external_id_format check (external_id ~ '^[a-zA-Z0-9_-]{1,100}$')
);

create unique index payments_external_id_uidx on public.payments (external_id);
create unique index payments_fapshi_trans_id_uidx
  on public.payments (fapshi_trans_id)
  where fapshi_trans_id is not null;

-- At most one successful payment per purchase
create unique index payments_one_success_per_purchase_uidx
  on public.payments (purchase_id)
  where status = 'successful';

create index payments_purchase_id_idx on public.payments (purchase_id);
create index payments_buyer_id_idx on public.payments (buyer_id);
create index payments_status_idx on public.payments (status, created_at desc);

create trigger payments_set_updated_at
before update on public.payments
for each row execute function public.set_updated_at();

create table public.payment_webhook_events (
  id uuid primary key default gen_random_uuid(),
  fapshi_trans_id text not null,
  trans_type text,
  status text not null,
  payload jsonb not null,
  processing_status text not null default 'received'
    check (processing_status in ('received', 'processed', 'ignored', 'failed')),
  error_message text,
  payment_id uuid references public.payments (id),
  withdrawal_id uuid,
  idempotency_key text generated always as (
    fapshi_trans_id || '|' || status || '|' || coalesce(trans_type, '')
  ) stored,
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  constraint payment_webhook_events_idem_key unique (idempotency_key)
);

create index payment_webhook_events_created_idx
  on public.payment_webhook_events (created_at desc);

-- ---------------------------------------------------------------------------
-- Vendor wallets + immutable ledger
-- ---------------------------------------------------------------------------

create table public.vendor_wallets (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null unique references public.users (id) on delete restrict,
  pending_balance_xaf bigint not null default 0 check (pending_balance_xaf >= 0),
  available_balance_xaf bigint not null default 0 check (available_balance_xaf >= 0),
  withdrawal_pending_balance_xaf bigint not null default 0 check (withdrawal_pending_balance_xaf >= 0),
  total_earned_xaf bigint not null default 0 check (total_earned_xaf >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger vendor_wallets_set_updated_at
before update on public.vendor_wallets
for each row execute function public.set_updated_at();

create table public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  wallet_id uuid references public.vendor_wallets (id),
  user_id uuid references public.users (id),
  purchase_id uuid references public.user_bought_laptops (id),
  payment_id uuid references public.payments (id),
  withdrawal_id uuid,
  txn_type public.wallet_txn_type not null,
  amount_xaf bigint not null check (amount_xaf > 0),
  balance_field text not null
    check (balance_field in (
      'pending_balance',
      'available_balance',
      'withdrawal_pending_balance',
      'platform_commission'
    )),
  previous_balance_xaf bigint not null,
  new_balance_xaf bigint not null,
  status public.wallet_txn_status not null default 'posted',
  unique_reference text not null,
  description text,
  created_at timestamptz not null default now(),
  created_by uuid references public.users (id),
  constraint wallet_transactions_balance_delta check (
    (new_balance_xaf = previous_balance_xaf + amount_xaf)
    or (new_balance_xaf = previous_balance_xaf - amount_xaf)
  )
);

create unique index wallet_transactions_unique_reference_uidx
  on public.wallet_transactions (unique_reference);

create index wallet_transactions_wallet_id_idx
  on public.wallet_transactions (wallet_id, created_at desc);

create index wallet_transactions_purchase_id_idx
  on public.wallet_transactions (purchase_id);

create index wallet_transactions_user_id_idx
  on public.wallet_transactions (user_id, created_at desc);

-- ---------------------------------------------------------------------------
-- Computer inspection (releases pending → available)
-- ---------------------------------------------------------------------------

create table public.computer_inspections (
  id uuid primary key default gen_random_uuid(),
  purchase_id uuid not null unique references public.user_bought_laptops (id) on delete restrict,
  vendor_id uuid not null references public.users (id),
  buyer_id uuid not null references public.users (id),
  laptop_for_sale_id uuid not null references public.laptops_for_sale (id),
  status public.inspection_status not null default 'pending_inspection',
  vendor_earnings_xaf integer not null check (vendor_earnings_xaf > 0),
  notes text,
  reviewed_at timestamptz,
  reviewed_by uuid references public.users (id),
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index computer_inspections_status_idx
  on public.computer_inspections (status, created_at desc);

create index computer_inspections_vendor_id_idx
  on public.computer_inspections (vendor_id);

create trigger computer_inspections_set_updated_at
before update on public.computer_inspections
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Vendor payout methods + withdrawals
-- ---------------------------------------------------------------------------

create table public.vendor_payout_methods (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.users (id) on delete cascade,
  medium public.payout_medium not null,
  phone text not null,
  label text,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint vendor_payout_methods_phone_digits check (
    char_length(regexp_replace(phone, '\D', '', 'g')) between 9 and 12
  )
);

create unique index vendor_payout_methods_vendor_phone_uidx
  on public.vendor_payout_methods (vendor_id, medium, phone);

create trigger vendor_payout_methods_set_updated_at
before update on public.vendor_payout_methods
for each row execute function public.set_updated_at();

create table public.withdrawals (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.users (id) on delete restrict,
  wallet_id uuid not null references public.vendor_wallets (id) on delete restrict,
  amount_xaf integer not null check (amount_xaf >= 100),
  medium public.payout_medium not null,
  phone text not null,
  external_id text not null,
  fapshi_trans_id text,
  status public.withdrawal_status not null default 'pending',
  awaiting_funds boolean not null default false,
  fapshi_error text,
  raw_status_payload jsonb,
  initiated_at timestamptz,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint withdrawals_external_id_format check (external_id ~ '^[a-zA-Z0-9_-]{1,100}$')
);

create unique index withdrawals_external_id_uidx on public.withdrawals (external_id);
create unique index withdrawals_fapshi_trans_id_uidx
  on public.withdrawals (fapshi_trans_id)
  where fapshi_trans_id is not null;

create index withdrawals_vendor_status_idx
  on public.withdrawals (vendor_id, status, created_at desc);

create index withdrawals_awaiting_funds_idx
  on public.withdrawals (awaiting_funds)
  where awaiting_funds = true;

create trigger withdrawals_set_updated_at
before update on public.withdrawals
for each row execute function public.set_updated_at();

alter table public.wallet_transactions
  add constraint wallet_transactions_withdrawal_id_fkey
  foreign key (withdrawal_id) references public.withdrawals (id);

alter table public.payment_webhook_events
  add constraint payment_webhook_events_withdrawal_id_fkey
  foreign key (withdrawal_id) references public.withdrawals (id);

-- ---------------------------------------------------------------------------
-- Money helpers
-- ---------------------------------------------------------------------------

create or replace function public.round_percent_xaf(amount_xaf integer, percent numeric)
returns integer
language sql
immutable
as $$
  select case
    when amount_xaf is null then null
    else round(amount_xaf::numeric * percent / 100.0)::integer
  end;
$$;

create or replace function public.compute_order_amounts(
  listing_price_xaf integer,
  delivery_fee_xaf integer,
  commission_percent numeric,
  gateway_fee_percent numeric
)
returns table (
  gateway_fee integer,
  platform_commission integer,
  vendor_earnings integer,
  total_amount integer
)
language sql
immutable
as $$
  select
    public.round_percent_xaf(listing_price_xaf, gateway_fee_percent) as gateway_fee,
    public.round_percent_xaf(listing_price_xaf, commission_percent) as platform_commission,
    listing_price_xaf - public.round_percent_xaf(listing_price_xaf, commission_percent) as vendor_earnings,
    listing_price_xaf
      + public.round_percent_xaf(listing_price_xaf, gateway_fee_percent)
      + greatest(coalesce(delivery_fee_xaf, 0), 0) as total_amount;
$$;

-- ---------------------------------------------------------------------------
-- Lock down financial columns on purchases (clients must use RPCs)
-- ---------------------------------------------------------------------------

create or replace function public.guard_purchase_financials()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Allowed: service_role, staff, or SECURITY DEFINER RPCs that set app.purchase_mutation=1
  if coalesce(auth.role(), '') = 'service_role' then
    return new;
  end if;
  if current_setting('app.purchase_mutation', true) = '1' then
    return new;
  end if;

  if tg_op = 'UPDATE' then
    if not public.is_staff() then
      if new.status is distinct from old.status
        or new.listing_price_xaf is distinct from old.listing_price_xaf
        or new.gateway_fee_xaf is distinct from old.gateway_fee_xaf
        or new.delivery_fee_xaf is distinct from old.delivery_fee_xaf
        or new.total_amount_xaf is distinct from old.total_amount_xaf
        or new.commission_percent is distinct from old.commission_percent
        or new.platform_commission_xaf is distinct from old.platform_commission_xaf
        or new.vendor_earnings_xaf is distinct from old.vendor_earnings_xaf
        or new.availability_confirmed_at is distinct from old.availability_confirmed_at
        or new.availability_confirmed_by is distinct from old.availability_confirmed_by
        or new.paid_at is distinct from old.paid_at
      then
        raise exception 'purchase_financials_locked' using errcode = 'P0001';
      end if;
    end if;
  end if;

  return new;
end;
$$;

create or replace function public._begin_purchase_mutation()
returns void
language plpgsql
as $$
begin
  perform set_config('app.purchase_mutation', '1', true);
end;
$$;

create trigger user_bought_laptops_guard_financials
before update on public.user_bought_laptops
for each row execute function public.guard_purchase_financials();

-- Prevent direct wallet balance edits from authenticated clients
create or replace function public.guard_wallet_balances()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if coalesce(auth.role(), '') = 'service_role' then
    return new;
  end if;
  -- Only security definer RPCs should update wallets; block table owners via RLS too.
  if tg_op in ('INSERT', 'UPDATE', 'DELETE') and not public.is_staff() then
    -- Staff also should not hand-edit; require service_role or definer context.
    -- Detect definer context via a session GUC set by our RPCs.
    if current_setting('app.wallet_mutation', true) is distinct from '1' then
      raise exception 'wallet_mutation_forbidden' using errcode = 'P0001';
    end if;
  end if;
  if current_setting('app.wallet_mutation', true) is distinct from '1'
     and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'wallet_mutation_forbidden' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger vendor_wallets_guard_balances
before insert or update or delete on public.vendor_wallets
for each row execute function public.guard_wallet_balances();

create or replace function public.guard_platform_commission_wallet()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if coalesce(auth.role(), '') = 'service_role' then
    return new;
  end if;
  if current_setting('app.wallet_mutation', true) is distinct from '1' then
    raise exception 'wallet_mutation_forbidden' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger platform_commission_wallet_guard
before insert or update or delete on public.platform_commission_wallet
for each row execute function public.guard_platform_commission_wallet();

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------

alter table public.platform_settings enable row level security;
alter table public.platform_commission_wallet enable row level security;
alter table public.payments enable row level security;
alter table public.payment_webhook_events enable row level security;
alter table public.vendor_wallets enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.computer_inspections enable row level security;
alter table public.vendor_payout_methods enable row level security;
alter table public.withdrawals enable row level security;

revoke all on table public.platform_settings from public, anon, authenticated;
revoke all on table public.platform_commission_wallet from public, anon, authenticated;
revoke all on table public.payments from public, anon, authenticated;
revoke all on table public.payment_webhook_events from public, anon, authenticated;
revoke all on table public.vendor_wallets from public, anon, authenticated;
revoke all on table public.wallet_transactions from public, anon, authenticated;
revoke all on table public.computer_inspections from public, anon, authenticated;
revoke all on table public.vendor_payout_methods from public, anon, authenticated;
revoke all on table public.withdrawals from public, anon, authenticated;

grant select on table public.platform_settings to authenticated;
grant select on table public.payments to authenticated;
grant select on table public.vendor_wallets to authenticated;
grant select on table public.wallet_transactions to authenticated;
grant select on table public.computer_inspections to authenticated;
grant select, insert, update, delete on table public.vendor_payout_methods to authenticated;
grant select on table public.withdrawals to authenticated;
grant select on table public.platform_commission_wallet to authenticated;

-- Settings: everyone authenticated can read; only staff update via RPC later
create policy "Authenticated can read platform settings"
  on public.platform_settings for select
  to authenticated
  using (true);

create policy "Staff can read platform commission wallet"
  on public.platform_commission_wallet for select
  to authenticated
  using (public.is_staff());

create policy "Buyer vendor or staff can read payments"
  on public.payments for select
  to authenticated
  using (
    buyer_id = auth.uid()
    or public.is_staff()
    or exists (
      select 1 from public.user_bought_laptops p
      where p.id = purchase_id and p.vendor_id = auth.uid()
    )
  );

create policy "Staff can read webhook events"
  on public.payment_webhook_events for select
  to authenticated
  using (public.is_staff());

create policy "Vendor or staff can read wallet"
  on public.vendor_wallets for select
  to authenticated
  using (vendor_id = auth.uid() or public.is_staff());

create policy "Owner or staff can read wallet transactions"
  on public.wallet_transactions for select
  to authenticated
  using (user_id = auth.uid() or public.is_staff());

create policy "Buyer vendor or staff can read inspections"
  on public.computer_inspections for select
  to authenticated
  using (
    buyer_id = auth.uid()
    or vendor_id = auth.uid()
    or public.is_staff()
  );

create policy "Vendor manages own payout methods"
  on public.vendor_payout_methods for all
  to authenticated
  using (vendor_id = auth.uid() or public.is_staff())
  with check (vendor_id = auth.uid() or public.is_staff());

create policy "Vendor or staff can read withdrawals"
  on public.withdrawals for select
  to authenticated
  using (vendor_id = auth.uid() or public.is_staff());

-- Block direct client writes; all purchase mutations go through SECURITY DEFINER RPCs
drop policy if exists "Users can create their own purchases" on public.user_bought_laptops;
drop policy if exists "Buyer, seller, and staff can update purchases" on public.user_bought_laptops;

revoke insert, update, delete on table public.user_bought_laptops from authenticated;
grant select on table public.user_bought_laptops to authenticated;
