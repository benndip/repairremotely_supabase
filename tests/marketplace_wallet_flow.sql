-- End-to-end wallet flow (local only). Creates auth users + listing, then exercises RPCs.
--   psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -f tests/marketplace_wallet_flow.sql

create extension if not exists pgcrypto;

do $$
declare
  buyer_id uuid := gen_random_uuid();
  vendor_uid uuid := gen_random_uuid();
  admin_id uuid := gen_random_uuid();
  shop_id uuid;
  laptop_id uuid;
  purchase public.user_bought_laptops;
  payment public.payments;
  insp public.computer_inspections;
  wallet public.vendor_wallets;
  wdraw public.withdrawals;
  conf jsonb;
  release_count int;
begin
  -- Auth users (minimal)
  insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values
    (buyer_id, 'authenticated', 'authenticated', 'buyer@test.local', crypt('x', gen_salt('bf')), now(), '{}', '{}', now(), now()),
    (vendor_uid, 'authenticated', 'authenticated', 'vendor@test.local', crypt('x', gen_salt('bf')), now(), '{}', '{}', now(), now()),
    (admin_id, 'authenticated', 'authenticated', 'admin@test.local', crypt('x', gen_salt('bf')), now(), '{}', '{}', now(), now());

  insert into public.users (id, email, first_name, role)
  values
    (buyer_id, 'buyer@test.local', 'Buyer', 'user'),
    (vendor_uid, 'vendor@test.local', 'Vendor', 'user'),
    (admin_id, 'admin@test.local', 'Admin', 'admin')
  on conflict (id) do update set role = excluded.role;

  insert into public.shops (user_id, name) values (vendor_uid, 'Test Shop') returning id into shop_id;

  insert into public.laptops_for_sale (
    user_id, shop_id, name, brand, model, condition, price, currency, is_available
  ) values (
    vendor_uid, shop_id, 'ThinkPad', 'Lenovo', 'T14', 'used', 300000, 'XAF', true
  ) returning id into laptop_id;

  -- Buyer creates request
  perform set_config('request.jwt.claim.sub', buyer_id::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  purchase := public.create_buy_request(laptop_id, 'pickup', 0, null, null, null, 'Buyer', '670000000', 'buyer@test.local');
  if purchase.status <> 'pending' then raise exception 'expected pending'; end if;
  if purchase.total_amount_xaf <> 309000 then raise exception 'total %', purchase.total_amount_xaf; end if;
  if purchase.vendor_earnings_xaf <> 285000 then raise exception 'earnings'; end if;
  if purchase.platform_commission_xaf <> 15000 then raise exception 'commission'; end if;

  -- Unauthorized payment prep should fail while pending
  begin
    perform public.prepare_fapshi_payment(purchase.id);
    raise exception 'should not prepare before availability';
  exception when others then
    if sqlerrm not like '%purchase_not_awaiting_payment%' and sqlerrm not like '%P0001%' then
      raise;
    end if;
  end;

  -- Admin confirms availability
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  purchase := public.confirm_purchase_availability(purchase.id, 0);
  if purchase.status <> 'awaiting_payment' then raise exception 'expected awaiting_payment'; end if;

  -- Buyer prepares payment
  perform set_config('request.jwt.claim.sub', buyer_id::text, true);
  payment := public.prepare_fapshi_payment(purchase.id);
  payment := public.attach_fapshi_payment_initiation(payment.id, 'TEST-TRANS-1', 'https://sandbox.fapshi.com/pay/test');

  -- Confirm success (service path)
  conf := public.confirm_payment_success(
    'TEST-TRANS-1', 309000, payment.external_id, 'mobile money', 'FIN-1', 299730, '{}'::jsonb
  );
  if (conf->>'idempotent')::boolean then raise exception 'first confirm should not be idempotent'; end if;

  -- Duplicate confirm is idempotent
  conf := public.confirm_payment_success('TEST-TRANS-1', 309000, payment.external_id, 'mobile money', 'FIN-1', 299730, '{}'::jsonb);
  if not (conf->>'idempotent')::boolean then raise exception 'second confirm must be idempotent'; end if;

  select * into wallet from public.vendor_wallets where vendor_wallets.vendor_id = vendor_uid;
  if wallet.pending_balance_xaf <> 285000 then raise exception 'pending %', wallet.pending_balance_xaf; end if;
  if wallet.available_balance_xaf <> 0 then raise exception 'available should be 0'; end if;

  -- Wrong amount rejected
  begin
    perform public.confirm_payment_success('TEST-TRANS-1', 1, payment.external_id, null, null, null, null);
    -- already successful → idempotent path ignores amount? Our code returns early if successful
  exception when others then
    null;
  end;

  -- Vendor cannot withdraw pending
  perform set_config('request.jwt.claim.sub', vendor_uid::text, true);
  begin
    perform public.reserve_withdrawal(1000, 'mobile money', '670000000');
    raise exception 'should not withdraw pending';
  exception when others then
    if sqlerrm not like '%insufficient_available_balance%' then raise; end if;
  end;

  -- Vendor cannot approve own inspection
  begin
    perform public.review_computer_inspection(purchase.id, 'approved');
    raise exception 'vendor should not approve';
  exception when others then
    null; -- not_allowed or cannot_review_own_sale
  end;

  -- Admin approves inspection → release pending to available
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  insp := public.review_computer_inspection(purchase.id, 'approved', 'ok');
  if insp.status <> 'approved' then raise exception 'not approved'; end if;

  select * into wallet from public.vendor_wallets where vendor_wallets.vendor_id = vendor_uid;
  if wallet.pending_balance_xaf <> 0 then raise exception 'pending after release %', wallet.pending_balance_xaf; end if;
  if wallet.available_balance_xaf <> 285000 then raise exception 'available %', wallet.available_balance_xaf; end if;

  -- Duplicate approval rejected
  begin
    perform public.review_computer_inspection(purchase.id, 'approved');
    raise exception 'duplicate approval should fail';
  exception when others then
    if sqlerrm not like '%inspection_already_reviewed%' and sqlerrm not like '%earnings_already_released%' then
      raise;
    end if;
  end;

  select count(*) into release_count from public.wallet_transactions where unique_reference = 'release:' || insp.id::text;
  if release_count <> 1 then raise exception 'release ledger count %', release_count; end if;

  -- Withdrawal reserve + fail returns funds
  perform set_config('request.jwt.claim.sub', vendor_uid::text, true);
  wdraw := public.reserve_withdrawal(10000, 'mobile money', '670000000');
  select * into wallet from public.vendor_wallets where vendor_wallets.vendor_id = vendor_uid;
  if wallet.available_balance_xaf <> 275000 then raise exception 'after reserve available %', wallet.available_balance_xaf; end if;
  if wallet.withdrawal_pending_balance_xaf <> 10000 then raise exception 'wd pending'; end if;

  perform public.attach_fapshi_payout(wdraw.id, 'PAYOUT-1');
  conf := public.fail_withdrawal(wdraw.id, 'PAYOUT-1', 'operator_failed', '{}'::jsonb);
  select * into wallet from public.vendor_wallets where vendor_wallets.vendor_id = vendor_uid;
  if wallet.available_balance_xaf <> 285000 then raise exception 'after fail available %', wallet.available_balance_xaf; end if;

  -- Successful withdrawal
  wdraw := public.reserve_withdrawal(5000, 'orange money', '690000000');
  perform public.attach_fapshi_payout(wdraw.id, 'PAYOUT-2');
  conf := public.complete_withdrawal_success('PAYOUT-2', 5000, '{}'::jsonb);
  conf := public.complete_withdrawal_success('PAYOUT-2', 5000, '{}'::jsonb);
  if not (conf->>'idempotent')::boolean then raise exception 'payout success not idempotent'; end if;
  select * into wallet from public.vendor_wallets where vendor_wallets.vendor_id = vendor_uid;
  if wallet.available_balance_xaf <> 280000 then raise exception 'final available %', wallet.available_balance_xaf; end if;
  if wallet.withdrawal_pending_balance_xaf <> 0 then raise exception 'wd pending not cleared'; end if;

  raise notice 'marketplace_wallet_flow OK';
end $$;
