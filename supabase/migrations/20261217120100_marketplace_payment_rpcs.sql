-- Atomic marketplace payment / wallet / inspection / withdrawal RPCs.
-- All balance mutations set app.wallet_mutation = 1 for the duration of the call.

create or replace function public._begin_wallet_mutation()
returns void
language plpgsql
as $$
begin
  perform set_config('app.wallet_mutation', '1', true);
end;
$$;

create or replace function public.ensure_vendor_wallet(p_vendor_id uuid)
returns public.vendor_wallets
language plpgsql
security definer
set search_path = public
as $$
declare
  w public.vendor_wallets;
begin
  perform public._begin_wallet_mutation();
  select * into w from public.vendor_wallets where vendor_id = p_vendor_id for update;
  if found then
    return w;
  end if;
  insert into public.vendor_wallets (vendor_id)
  values (p_vendor_id)
  returning * into w;
  return w;
end;
$$;

create or replace function public.generate_order_ref()
returns text
language plpgsql
as $$
declare
  candidate text;
begin
  loop
    candidate := 'RR-B' || lpad((floor(random() * 100000))::int::text, 5, '0');
    exit when not exists (
      select 1 from public.user_bought_laptops where order_ref = candidate
    );
  end loop;
  return candidate;
end;
$$;

-- ---------------------------------------------------------------------------
-- Buyer creates a purchase request (pending admin availability confirm)
-- ---------------------------------------------------------------------------

create or replace function public.create_buy_request(
  p_laptop_id uuid,
  p_delivery_mode text,
  p_delivery_fee_xaf integer default 0,
  p_delivery_town text default null,
  p_delivery_address text default null,
  p_delivery_landmark text default null,
  p_buyer_name text default null,
  p_buyer_phone text default null,
  p_buyer_email text default null
)
returns public.user_bought_laptops
language plpgsql
security definer
set search_path = public
as $$
declare
  lid public.laptops_for_sale;
  settings public.platform_settings;
  amounts record;
  purchase public.user_bought_laptops;
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = 'P0001';
  end if;
  if p_delivery_mode not in ('delivery', 'pickup') then
    raise exception 'bad_delivery_mode' using errcode = 'P0001';
  end if;
  if coalesce(p_delivery_fee_xaf, 0) < 0 then
    raise exception 'bad_delivery_fee' using errcode = 'P0001';
  end if;

  perform public._begin_purchase_mutation();

  select * into lid from public.laptops_for_sale where id = p_laptop_id for share;
  if not found then
    raise exception 'laptop_not_found' using errcode = 'P0001';
  end if;
  if coalesce(lid.is_available, false) is not true then
    raise exception 'laptop_unavailable' using errcode = 'P0001';
  end if;
  if lid.user_id = uid then
    raise exception 'cannot_buy_own_listing' using errcode = 'P0001';
  end if;
  if lid.price is null or lid.price < 100 then
    raise exception 'invalid_listing_price' using errcode = 'P0001';
  end if;

  -- One open request per buyer+laptop
  if exists (
    select 1 from public.user_bought_laptops
    where user_id = uid
      and laptop_for_sale_id = p_laptop_id
      and status in ('pending', 'awaiting_payment', 'paid', 'pending_inspection')
  ) then
    raise exception 'purchase_already_open' using errcode = 'P0001';
  end if;

  select * into settings from public.platform_settings where id = 1;
  select * into amounts
  from public.compute_order_amounts(
    lid.price::integer,
    coalesce(p_delivery_fee_xaf, 0),
    settings.commission_percent,
    settings.gateway_fee_percent
  );

  insert into public.user_bought_laptops (
    user_id,
    laptop_for_sale_id,
    payment_method,
    status,
    vendor_id,
    shop_id,
    listing_price_xaf,
    gateway_fee_xaf,
    delivery_fee_xaf,
    total_amount_xaf,
    commission_percent,
    platform_commission_xaf,
    vendor_earnings_xaf,
    delivery_mode,
    delivery_town,
    delivery_address,
    delivery_landmark,
    buyer_name,
    buyer_phone,
    buyer_email,
    order_ref
  ) values (
    uid,
    p_laptop_id,
    'MoMo',
    'pending',
    lid.user_id,
    lid.shop_id,
    lid.price::integer,
    amounts.gateway_fee,
    coalesce(p_delivery_fee_xaf, 0),
    amounts.total_amount,
    settings.commission_percent,
    amounts.platform_commission,
    amounts.vendor_earnings,
    p_delivery_mode,
    nullif(trim(coalesce(p_delivery_town, '')), ''),
    nullif(trim(coalesce(p_delivery_address, '')), ''),
    nullif(trim(coalesce(p_delivery_landmark, '')), ''),
    nullif(trim(coalesce(p_buyer_name, '')), ''),
    nullif(trim(coalesce(p_buyer_phone, '')), ''),
    nullif(trim(coalesce(p_buyer_email, '')), ''),
    public.generate_order_ref()
  )
  returning * into purchase;

  return purchase;
end;
$$;

revoke all on function public.create_buy_request from public, anon;
grant execute on function public.create_buy_request to authenticated;

-- ---------------------------------------------------------------------------
-- Admin confirms availability → awaiting_payment
-- ---------------------------------------------------------------------------

create or replace function public.confirm_purchase_availability(
  p_purchase_id uuid,
  p_delivery_fee_xaf integer default null
)
returns public.user_bought_laptops
language plpgsql
security definer
set search_path = public
as $$
declare
  purchase public.user_bought_laptops;
  settings public.platform_settings;
  amounts record;
  fee integer;
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  perform public._begin_purchase_mutation();

  select * into purchase
  from public.user_bought_laptops
  where id = p_purchase_id
  for update;

  if not found then
    raise exception 'purchase_not_found' using errcode = 'P0001';
  end if;
  if purchase.status is distinct from 'pending' then
    raise exception 'purchase_not_pending' using errcode = 'P0001';
  end if;

  select * into settings from public.platform_settings where id = 1;
  fee := coalesce(p_delivery_fee_xaf, purchase.delivery_fee_xaf, 0);
  if fee < 0 then
    raise exception 'bad_delivery_fee' using errcode = 'P0001';
  end if;

  select * into amounts
  from public.compute_order_amounts(
    purchase.listing_price_xaf,
    fee,
    coalesce(purchase.commission_percent, settings.commission_percent),
    settings.gateway_fee_percent
  );

  update public.user_bought_laptops
  set
    status = 'awaiting_payment',
    delivery_fee_xaf = fee,
    gateway_fee_xaf = amounts.gateway_fee,
    platform_commission_xaf = amounts.platform_commission,
    vendor_earnings_xaf = amounts.vendor_earnings,
    total_amount_xaf = amounts.total_amount,
    commission_percent = coalesce(purchase.commission_percent, settings.commission_percent),
    availability_confirmed_at = now(),
    availability_confirmed_by = auth.uid()
  where id = p_purchase_id
  returning * into purchase;

  return purchase;
end;
$$;

revoke all on function public.confirm_purchase_availability from public, anon;
grant execute on function public.confirm_purchase_availability to authenticated;

create or replace function public.list_pending_buy_requests()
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
        p.*,
        l.brand,
        l.model,
        l.name as laptop_name,
        l.price as listed_price
      from public.user_bought_laptops p
      join public.laptops_for_sale l on l.id = p.laptop_for_sale_id
      where p.status = 'pending'
    ) x
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.list_pending_buy_requests from public, anon;
grant execute on function public.list_pending_buy_requests to authenticated;

-- ---------------------------------------------------------------------------
-- Prepare payment row before calling Fapshi (Edge Function)
-- ---------------------------------------------------------------------------

create or replace function public.prepare_fapshi_payment(p_purchase_id uuid)
returns public.payments
language plpgsql
security definer
set search_path = public
as $$
declare
  purchase public.user_bought_laptops;
  existing public.payments;
  payment public.payments;
  uid uuid := auth.uid();
  ext text;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = 'P0001';
  end if;

  select * into purchase
  from public.user_bought_laptops
  where id = p_purchase_id
  for update;

  if not found then
    raise exception 'purchase_not_found' using errcode = 'P0001';
  end if;
  if purchase.user_id is distinct from uid and not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if purchase.status is distinct from 'awaiting_payment' then
    raise exception 'purchase_not_awaiting_payment' using errcode = 'P0001';
  end if;
  if purchase.total_amount_xaf is null or purchase.total_amount_xaf < 100 then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;

  -- Reuse open payment attempt if still created/pending
  select * into existing
  from public.payments
  where purchase_id = p_purchase_id
    and status in ('created', 'pending')
  order by created_at desc
  limit 1
  for update;

  if found and existing.payment_link is not null then
    return existing;
  end if;

  if exists (
    select 1 from public.payments
    where purchase_id = p_purchase_id and status = 'successful'
  ) then
    raise exception 'purchase_already_paid' using errcode = 'P0001';
  end if;

  ext := replace(p_purchase_id::text, '-', '') || 'a' || to_char(now(), 'YYMMDDHH24MISS');
  ext := left(ext, 100);

  insert into public.payments (
    purchase_id,
    buyer_id,
    amount_xaf,
    external_id,
    status
  ) values (
    p_purchase_id,
    purchase.user_id,
    purchase.total_amount_xaf,
    ext,
    'created'
  )
  returning * into payment;

  return payment;
end;
$$;

revoke all on function public.prepare_fapshi_payment from public, anon;
grant execute on function public.prepare_fapshi_payment to authenticated;

create or replace function public.attach_fapshi_payment_initiation(
  p_payment_id uuid,
  p_fapshi_trans_id text,
  p_payment_link text
)
returns public.payments
language plpgsql
security definer
set search_path = public
as $$
declare
  payment public.payments;
begin
  -- Called by Edge Functions with user JWT or service role after Fapshi responds
  if auth.uid() is null and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'not_authenticated' using errcode = 'P0001';
  end if;

  update public.payments
  set
    fapshi_trans_id = p_fapshi_trans_id,
    payment_link = p_payment_link,
    status = 'pending',
    initiated_at = now()
  where id = p_payment_id
    and status in ('created', 'pending')
    and (
      buyer_id = auth.uid()
      or public.is_staff()
      or coalesce(auth.role(), '') = 'service_role'
    )
  returning * into payment;

  if not found then
    raise exception 'payment_attach_failed' using errcode = 'P0001';
  end if;
  return payment;
end;
$$;

revoke all on function public.attach_fapshi_payment_initiation from public, anon;
grant execute on function public.attach_fapshi_payment_initiation to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Confirm successful collection (idempotent) — credits pending + commission
-- ---------------------------------------------------------------------------

create or replace function public.confirm_payment_success(
  p_fapshi_trans_id text,
  p_amount_xaf integer,
  p_external_id text default null,
  p_medium text default null,
  p_financial_trans_id text default null,
  p_revenue_xaf integer default null,
  p_raw_payload jsonb default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  payment public.payments;
  purchase public.user_bought_laptops;
  wallet public.vendor_wallets;
  platform public.platform_commission_wallet;
  medium_mapped public.payment_method;
  already boolean := false;
begin
  perform public._begin_wallet_mutation();
  perform public._begin_purchase_mutation();

  select * into payment
  from public.payments
  where fapshi_trans_id = p_fapshi_trans_id
     or (p_external_id is not null and external_id = p_external_id)
  order by case when fapshi_trans_id = p_fapshi_trans_id then 0 else 1 end
  limit 1
  for update;

  if not found then
    raise exception 'payment_not_found' using errcode = 'P0001';
  end if;

  if payment.status = 'successful' then
    return jsonb_build_object(
      'ok', true,
      'idempotent', true,
      'payment_id', payment.id,
      'purchase_id', payment.purchase_id
    );
  end if;

  if payment.status in ('failed', 'expired', 'cancelled') then
    raise exception 'payment_terminal_failed' using errcode = 'P0001';
  end if;

  if payment.amount_xaf is distinct from p_amount_xaf then
    raise exception 'amount_mismatch' using errcode = 'P0001';
  end if;

  if p_external_id is not null and payment.external_id is distinct from p_external_id then
    raise exception 'external_id_mismatch' using errcode = 'P0001';
  end if;

  select * into purchase
  from public.user_bought_laptops
  where id = payment.purchase_id
  for update;

  if purchase.status = 'paid' or purchase.status = 'pending_inspection' then
    -- Payment row not yet successful but purchase already advanced — heal payment row only
    already := true;
  elsif purchase.status is distinct from 'awaiting_payment' then
    raise exception 'purchase_not_awaiting_payment' using errcode = 'P0001';
  end if;

  medium_mapped := case
    when lower(coalesce(p_medium, '')) in ('orange money', 'om') then 'OM'::public.payment_method
    when lower(coalesce(p_medium, '')) in ('mobile money', 'momo', 'mtn') then 'MoMo'::public.payment_method
    else payment.payment_method
  end;

  update public.payments
  set
    status = 'successful',
    fapshi_trans_id = coalesce(fapshi_trans_id, p_fapshi_trans_id),
    fapshi_medium = p_medium,
    fapshi_financial_trans_id = p_financial_trans_id,
    fapshi_revenue_xaf = p_revenue_xaf,
    payment_method = coalesce(medium_mapped, payment_method),
    raw_status_payload = coalesce(p_raw_payload, raw_status_payload),
    confirmed_at = now()
  where id = payment.id;

  if already then
    return jsonb_build_object(
      'ok', true,
      'idempotent', true,
      'payment_id', payment.id,
      'purchase_id', purchase.id
    );
  end if;

  -- Credit vendor pending + platform commission once
  if exists (
    select 1 from public.wallet_transactions
    where unique_reference = 'paycred:' || payment.id::text
  ) then
    update public.user_bought_laptops
    set status = 'pending_inspection', paid_at = coalesce(paid_at, now()), payment_method = coalesce(medium_mapped, payment_method)
    where id = purchase.id;

    return jsonb_build_object(
      'ok', true,
      'idempotent', true,
      'payment_id', payment.id,
      'purchase_id', purchase.id
    );
  end if;

  wallet := public.ensure_vendor_wallet(purchase.vendor_id);

  select * into wallet from public.vendor_wallets where id = wallet.id for update;
  select * into platform from public.platform_commission_wallet where id = 1 for update;

  insert into public.wallet_transactions (
    wallet_id, user_id, purchase_id, payment_id,
    txn_type, amount_xaf, balance_field,
    previous_balance_xaf, new_balance_xaf,
    unique_reference, description
  ) values (
    wallet.id, purchase.vendor_id, purchase.id, payment.id,
    'payment_credit', purchase.vendor_earnings_xaf, 'pending_balance',
    wallet.pending_balance_xaf,
    wallet.pending_balance_xaf + purchase.vendor_earnings_xaf,
    'paycred:' || payment.id::text,
    'Vendor pending earnings for order ' || coalesce(purchase.order_ref, purchase.id::text)
  );

  update public.vendor_wallets
  set
    pending_balance_xaf = pending_balance_xaf + purchase.vendor_earnings_xaf,
    total_earned_xaf = total_earned_xaf + purchase.vendor_earnings_xaf
  where id = wallet.id;

  insert into public.wallet_transactions (
    wallet_id, user_id, purchase_id, payment_id,
    txn_type, amount_xaf, balance_field,
    previous_balance_xaf, new_balance_xaf,
    unique_reference, description
  ) values (
    null, null, purchase.id, payment.id,
    'commission_credit', purchase.platform_commission_xaf, 'platform_commission',
    platform.balance_xaf,
    platform.balance_xaf + purchase.platform_commission_xaf,
    'commcred:' || payment.id::text,
    'Platform commission for order ' || coalesce(purchase.order_ref, purchase.id::text)
  );

  update public.platform_commission_wallet
  set
    balance_xaf = balance_xaf + purchase.platform_commission_xaf,
    total_earned_xaf = total_earned_xaf + purchase.platform_commission_xaf,
    updated_at = now()
  where id = 1;

  insert into public.computer_inspections (
    purchase_id, vendor_id, buyer_id, laptop_for_sale_id,
    status, vendor_earnings_xaf
  ) values (
    purchase.id, purchase.vendor_id, purchase.user_id, purchase.laptop_for_sale_id,
    'pending_inspection', purchase.vendor_earnings_xaf
  )
  on conflict (purchase_id) do nothing;

  update public.user_bought_laptops
  set
    status = 'pending_inspection',
    paid_at = now(),
    payment_method = coalesce(medium_mapped, payment_method)
  where id = purchase.id;

  -- Mark listing unavailable after successful purchase
  update public.laptops_for_sale
  set is_available = false
  where id = purchase.laptop_for_sale_id;

  return jsonb_build_object(
    'ok', true,
    'idempotent', false,
    'payment_id', payment.id,
    'purchase_id', purchase.id,
    'vendor_earnings_xaf', purchase.vendor_earnings_xaf,
    'platform_commission_xaf', purchase.platform_commission_xaf
  );
end;
$$;

revoke all on function public.confirm_payment_success from public, anon, authenticated;
grant execute on function public.confirm_payment_success to service_role;

create or replace function public.mark_payment_status(
  p_fapshi_trans_id text,
  p_status public.payment_status,
  p_raw_payload jsonb default null
)
returns public.payments
language plpgsql
security definer
set search_path = public
as $$
declare
  payment public.payments;
begin
  if p_status not in ('failed', 'expired', 'pending', 'created') then
    raise exception 'bad_status' using errcode = 'P0001';
  end if;

  update public.payments
  set
    status = case
      when status = 'successful' then status
      else p_status
    end,
    raw_status_payload = coalesce(p_raw_payload, raw_status_payload)
  where fapshi_trans_id = p_fapshi_trans_id
  returning * into payment;

  if not found then
    raise exception 'payment_not_found' using errcode = 'P0001';
  end if;
  return payment;
end;
$$;

revoke all on function public.mark_payment_status from public, anon, authenticated;
grant execute on function public.mark_payment_status to service_role;

-- ---------------------------------------------------------------------------
-- Admin inspection approval / rejection
-- ---------------------------------------------------------------------------

create or replace function public.review_computer_inspection(
  p_purchase_id uuid,
  p_decision text,
  p_notes text default null,
  p_rejection_reason text default null
)
returns public.computer_inspections
language plpgsql
security definer
set search_path = public
as $$
declare
  insp public.computer_inspections;
  wallet public.vendor_wallets;
  purchase public.user_bought_laptops;
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_decision not in ('approved', 'rejected') then
    raise exception 'bad_decision' using errcode = 'P0001';
  end if;

  perform public._begin_wallet_mutation();
  perform public._begin_purchase_mutation();

  select * into insp
  from public.computer_inspections
  where purchase_id = p_purchase_id
  for update;

  if not found then
    raise exception 'inspection_not_found' using errcode = 'P0001';
  end if;
  if insp.status is distinct from 'pending_inspection' then
    raise exception 'inspection_already_reviewed' using errcode = 'P0001';
  end if;

  -- Vendors cannot approve their own (staff check already); extra guard:
  if insp.vendor_id = auth.uid() then
    raise exception 'cannot_review_own_sale' using errcode = 'P0001';
  end if;

  select * into purchase
  from public.user_bought_laptops
  where id = p_purchase_id
  for update;

  if purchase.paid_at is null and purchase.status not in ('paid', 'pending_inspection') then
    raise exception 'purchase_not_paid' using errcode = 'P0001';
  end if;

  if p_decision = 'rejected' then
    update public.computer_inspections
    set
      status = 'rejected',
      reviewed_at = now(),
      reviewed_by = auth.uid(),
      notes = p_notes,
      rejection_reason = coalesce(p_rejection_reason, p_notes)
    where id = insp.id
    returning * into insp;

    -- Funds remain in pending; dispute handling is manual (no auto-release)
    return insp;
  end if;

  -- Approve: pending → available (once)
  if exists (
    select 1 from public.wallet_transactions
    where unique_reference = 'release:' || insp.id::text
  ) then
    raise exception 'earnings_already_released' using errcode = 'P0001';
  end if;

  wallet := public.ensure_vendor_wallet(insp.vendor_id);
  select * into wallet from public.vendor_wallets where id = wallet.id for update;

  if wallet.pending_balance_xaf < insp.vendor_earnings_xaf then
    raise exception 'insufficient_pending_balance' using errcode = 'P0001';
  end if;

  insert into public.wallet_transactions (
    wallet_id, user_id, purchase_id,
    txn_type, amount_xaf, balance_field,
    previous_balance_xaf, new_balance_xaf,
    unique_reference, description, created_by
  ) values (
    wallet.id, insp.vendor_id, insp.purchase_id,
    'pending_to_available', insp.vendor_earnings_xaf, 'available_balance',
    wallet.available_balance_xaf,
    wallet.available_balance_xaf + insp.vendor_earnings_xaf,
    'release:' || insp.id::text,
    'Inspection approved — earnings available',
    auth.uid()
  );

  update public.vendor_wallets
  set
    pending_balance_xaf = pending_balance_xaf - insp.vendor_earnings_xaf,
    available_balance_xaf = available_balance_xaf + insp.vendor_earnings_xaf
  where id = wallet.id;

  update public.computer_inspections
  set
    status = 'approved',
    reviewed_at = now(),
    reviewed_by = auth.uid(),
    notes = p_notes
  where id = insp.id
  returning * into insp;

  update public.user_bought_laptops
  set status = 'completed'
  where id = purchase.id;

  return insp;
end;
$$;

revoke all on function public.review_computer_inspection from public, anon;
grant execute on function public.review_computer_inspection to authenticated;

create or replace function public.list_pending_inspections()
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
        i.*,
        p.order_ref,
        p.listing_price_xaf,
        p.total_amount_xaf,
        l.brand,
        l.model,
        l.name as laptop_name
      from public.computer_inspections i
      join public.user_bought_laptops p on p.id = i.purchase_id
      join public.laptops_for_sale l on l.id = i.laptop_for_sale_id
      where i.status = 'pending_inspection'
    ) x
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.list_pending_inspections from public, anon;
grant execute on function public.list_pending_inspections to authenticated;

-- ---------------------------------------------------------------------------
-- Withdrawals
-- ---------------------------------------------------------------------------

create or replace function public.reserve_withdrawal(
  p_amount_xaf integer,
  p_medium public.payout_medium,
  p_phone text
)
returns public.withdrawals
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  wallet public.vendor_wallets;
  settings public.platform_settings;
  wdraw public.withdrawals;
  ext text;
  phone_digits text;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = 'P0001';
  end if;

  perform public._begin_wallet_mutation();

  phone_digits := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  if char_length(phone_digits) < 9 then
    raise exception 'invalid_phone' using errcode = 'P0001';
  end if;
  -- Normalize to local 9-digit style when 237 prefix present
  if phone_digits like '237%' and char_length(phone_digits) >= 12 then
    phone_digits := right(phone_digits, 9);
  end if;

  select * into settings from public.platform_settings where id = 1;
  if p_amount_xaf < settings.min_withdrawal_xaf or p_amount_xaf > settings.max_withdrawal_xaf then
    raise exception 'amount_out_of_limits' using errcode = 'P0001';
  end if;

  wallet := public.ensure_vendor_wallet(uid);
  select * into wallet from public.vendor_wallets where id = wallet.id for update;

  if wallet.available_balance_xaf < p_amount_xaf then
    raise exception 'insufficient_available_balance' using errcode = 'P0001';
  end if;

  -- Block concurrent double-spend: no second open reservation while one is active
  if exists (
    select 1 from public.withdrawals
    where vendor_id = uid
      and status in ('pending', 'awaiting_funds', 'processing')
  ) then
    raise exception 'withdrawal_already_open' using errcode = 'P0001';
  end if;

  ext := left('wd' || replace(gen_random_uuid()::text, '-', ''), 100);

  insert into public.withdrawals (
    vendor_id, wallet_id, amount_xaf, medium, phone, external_id, status
  ) values (
    uid, wallet.id, p_amount_xaf, p_medium, phone_digits, ext, 'pending'
  )
  returning * into wdraw;

  insert into public.wallet_transactions (
    wallet_id, user_id, withdrawal_id,
    txn_type, amount_xaf, balance_field,
    previous_balance_xaf, new_balance_xaf,
    unique_reference, description
  ) values (
    wallet.id, uid, wdraw.id,
    'withdrawal_reservation', p_amount_xaf, 'withdrawal_pending_balance',
    wallet.withdrawal_pending_balance_xaf,
    wallet.withdrawal_pending_balance_xaf + p_amount_xaf,
    'wdres:' || wdraw.id::text,
    'Withdrawal reservation'
  );

  update public.vendor_wallets
  set
    available_balance_xaf = available_balance_xaf - p_amount_xaf,
    withdrawal_pending_balance_xaf = withdrawal_pending_balance_xaf + p_amount_xaf
  where id = wallet.id;

  return wdraw;
end;
$$;

revoke all on function public.reserve_withdrawal from public, anon;
grant execute on function public.reserve_withdrawal to authenticated;

create or replace function public.mark_withdrawal_awaiting_funds(p_withdrawal_id uuid)
returns public.withdrawals
language plpgsql
security definer
set search_path = public
as $$
declare
  wdraw public.withdrawals;
begin
  update public.withdrawals
  set status = 'awaiting_funds', awaiting_funds = true
  where id = p_withdrawal_id
    and status in ('pending', 'awaiting_funds')
  returning * into wdraw;
  if not found then
    raise exception 'withdrawal_not_found' using errcode = 'P0001';
  end if;
  return wdraw;
end;
$$;

revoke all on function public.mark_withdrawal_awaiting_funds from public, anon, authenticated;
grant execute on function public.mark_withdrawal_awaiting_funds to service_role;

create or replace function public.attach_fapshi_payout(
  p_withdrawal_id uuid,
  p_fapshi_trans_id text
)
returns public.withdrawals
language plpgsql
security definer
set search_path = public
as $$
declare
  wdraw public.withdrawals;
begin
  update public.withdrawals
  set
    fapshi_trans_id = p_fapshi_trans_id,
    status = 'processing',
    awaiting_funds = false,
    initiated_at = now()
  where id = p_withdrawal_id
    and status in ('pending', 'awaiting_funds', 'processing')
    and (fapshi_trans_id is null or fapshi_trans_id = p_fapshi_trans_id)
  returning * into wdraw;

  if not found then
    raise exception 'withdrawal_attach_failed' using errcode = 'P0001';
  end if;
  return wdraw;
end;
$$;

revoke all on function public.attach_fapshi_payout from public, anon, authenticated;
grant execute on function public.attach_fapshi_payout to service_role;

create or replace function public.complete_withdrawal_success(
  p_fapshi_trans_id text,
  p_amount_xaf integer default null,
  p_raw_payload jsonb default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  wdraw public.withdrawals;
  wallet public.vendor_wallets;
begin
  perform public._begin_wallet_mutation();

  select * into wdraw
  from public.withdrawals
  where fapshi_trans_id = p_fapshi_trans_id
  for update;

  if not found then
    raise exception 'withdrawal_not_found' using errcode = 'P0001';
  end if;

  if wdraw.status = 'successful' then
    return jsonb_build_object('ok', true, 'idempotent', true, 'withdrawal_id', wdraw.id);
  end if;

  if wdraw.status not in ('processing', 'pending', 'awaiting_funds') then
    raise exception 'withdrawal_bad_status' using errcode = 'P0001';
  end if;

  if p_amount_xaf is not null and p_amount_xaf is distinct from wdraw.amount_xaf then
    raise exception 'amount_mismatch' using errcode = 'P0001';
  end if;

  if exists (
    select 1 from public.wallet_transactions
    where unique_reference = 'wdsuccess:' || wdraw.id::text
  ) then
    update public.withdrawals
    set status = 'successful', confirmed_at = coalesce(confirmed_at, now()), raw_status_payload = coalesce(p_raw_payload, raw_status_payload)
    where id = wdraw.id;
    return jsonb_build_object('ok', true, 'idempotent', true, 'withdrawal_id', wdraw.id);
  end if;

  select * into wallet from public.vendor_wallets where id = wdraw.wallet_id for update;

  if wallet.withdrawal_pending_balance_xaf < wdraw.amount_xaf then
    raise exception 'insufficient_withdrawal_pending' using errcode = 'P0001';
  end if;

  insert into public.wallet_transactions (
    wallet_id, user_id, withdrawal_id,
    txn_type, amount_xaf, balance_field,
    previous_balance_xaf, new_balance_xaf,
    unique_reference, description
  ) values (
    wallet.id, wdraw.vendor_id, wdraw.id,
    'withdrawal_success', wdraw.amount_xaf, 'withdrawal_pending_balance',
    wallet.withdrawal_pending_balance_xaf,
    wallet.withdrawal_pending_balance_xaf - wdraw.amount_xaf,
    'wdsuccess:' || wdraw.id::text,
    'Withdrawal paid out via Fapshi'
  );

  update public.vendor_wallets
  set withdrawal_pending_balance_xaf = withdrawal_pending_balance_xaf - wdraw.amount_xaf
  where id = wallet.id;

  update public.withdrawals
  set
    status = 'successful',
    awaiting_funds = false,
    confirmed_at = now(),
    raw_status_payload = coalesce(p_raw_payload, raw_status_payload)
  where id = wdraw.id;

  return jsonb_build_object('ok', true, 'idempotent', false, 'withdrawal_id', wdraw.id);
end;
$$;

revoke all on function public.complete_withdrawal_success from public, anon, authenticated;
grant execute on function public.complete_withdrawal_success to service_role;

create or replace function public.fail_withdrawal(
  p_withdrawal_id uuid default null,
  p_fapshi_trans_id text default null,
  p_error text default null,
  p_raw_payload jsonb default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  wdraw public.withdrawals;
  wallet public.vendor_wallets;
begin
  perform public._begin_wallet_mutation();

  if p_withdrawal_id is not null then
    select * into wdraw from public.withdrawals where id = p_withdrawal_id for update;
  else
    select * into wdraw from public.withdrawals where fapshi_trans_id = p_fapshi_trans_id for update;
  end if;

  if not found then
    raise exception 'withdrawal_not_found' using errcode = 'P0001';
  end if;

  if wdraw.status = 'failed' then
    return jsonb_build_object('ok', true, 'idempotent', true, 'withdrawal_id', wdraw.id);
  end if;
  if wdraw.status = 'successful' then
    raise exception 'withdrawal_already_successful' using errcode = 'P0001';
  end if;
  if wdraw.status = 'cancelled' then
    raise exception 'withdrawal_cancelled' using errcode = 'P0001';
  end if;

  if exists (
    select 1 from public.wallet_transactions
    where unique_reference = 'wdfail:' || wdraw.id::text
  ) then
    update public.withdrawals
    set status = 'failed', fapshi_error = coalesce(p_error, fapshi_error), raw_status_payload = coalesce(p_raw_payload, raw_status_payload)
    where id = wdraw.id;
    return jsonb_build_object('ok', true, 'idempotent', true, 'withdrawal_id', wdraw.id);
  end if;

  select * into wallet from public.vendor_wallets where id = wdraw.wallet_id for update;

  insert into public.wallet_transactions (
    wallet_id, user_id, withdrawal_id,
    txn_type, amount_xaf, balance_field,
    previous_balance_xaf, new_balance_xaf,
    unique_reference, description
  ) values (
    wallet.id, wdraw.vendor_id, wdraw.id,
    'withdrawal_failed', wdraw.amount_xaf, 'available_balance',
    wallet.available_balance_xaf,
    wallet.available_balance_xaf + wdraw.amount_xaf,
    'wdfail:' || wdraw.id::text,
    'Withdrawal failed — funds returned to available'
  );

  update public.vendor_wallets
  set
    withdrawal_pending_balance_xaf = withdrawal_pending_balance_xaf - wdraw.amount_xaf,
    available_balance_xaf = available_balance_xaf + wdraw.amount_xaf
  where id = wallet.id;

  update public.withdrawals
  set
    status = 'failed',
    awaiting_funds = false,
    fapshi_error = p_error,
    raw_status_payload = coalesce(p_raw_payload, raw_status_payload),
    confirmed_at = now()
  where id = wdraw.id;

  return jsonb_build_object('ok', true, 'idempotent', false, 'withdrawal_id', wdraw.id);
end;
$$;

revoke all on function public.fail_withdrawal from public, anon, authenticated;
grant execute on function public.fail_withdrawal to service_role;

create or replace function public.update_platform_commission_percent(p_percent numeric)
returns public.platform_settings
language plpgsql
security definer
set search_path = public
as $$
declare
  settings public.platform_settings;
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_percent < 0 or p_percent > 100 then
    raise exception 'bad_percent' using errcode = 'P0001';
  end if;

  update public.platform_settings
  set commission_percent = p_percent, updated_at = now(), updated_by = auth.uid()
  where id = 1
  returning * into settings;
  return settings;
end;
$$;

revoke all on function public.update_platform_commission_percent from public, anon;
grant execute on function public.update_platform_commission_percent to authenticated;

create or replace function public.record_payment_webhook(
  p_fapshi_trans_id text,
  p_status text,
  p_trans_type text,
  p_payload jsonb
)
returns public.payment_webhook_events
language plpgsql
security definer
set search_path = public
as $$
declare
  ev public.payment_webhook_events;
begin
  insert into public.payment_webhook_events (
    fapshi_trans_id, status, trans_type, payload, processing_status
  ) values (
    p_fapshi_trans_id, p_status, p_trans_type, p_payload, 'received'
  )
  on conflict on constraint payment_webhook_events_idem_key
  do update set payload = excluded.payload
  returning * into ev;

  return ev;
end;
$$;

revoke all on function public.record_payment_webhook from public, anon, authenticated;
grant execute on function public.record_payment_webhook to service_role;
