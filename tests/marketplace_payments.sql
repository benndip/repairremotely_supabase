-- Marketplace payment / wallet regression checks (run against local DB).
-- Usage:
--   psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -f tests/marketplace_payments.sql

begin;

-- Fee math: P=300000 → gateway 9000, commission 15000, vendor 285000, total 309000
do $$
declare
  a record;
begin
  select * into a from public.compute_order_amounts(300000, 0, 5, 3);
  if a.gateway_fee <> 9000 then raise exception 'gateway_fee %', a.gateway_fee; end if;
  if a.platform_commission <> 15000 then raise exception 'commission %', a.platform_commission; end if;
  if a.vendor_earnings <> 285000 then raise exception 'vendor %', a.vendor_earnings; end if;
  if a.total_amount <> 309000 then raise exception 'total %', a.total_amount; end if;
  if a.platform_commission + a.vendor_earnings <> 300000 then
    raise exception 'split does not add up';
  end if;
end $$;

-- Rounding determinism: 100 XAF @ 5% → commission 5, vendor 95
do $$
declare
  a record;
begin
  select * into a from public.compute_order_amounts(100, 1500, 5, 3);
  if a.gateway_fee <> 3 then raise exception 'gateway %', a.gateway_fee; end if;
  if a.platform_commission <> 5 then raise exception 'comm %', a.platform_commission; end if;
  if a.vendor_earnings <> 95 then raise exception 'vendor %', a.vendor_earnings; end if;
  if a.total_amount <> 1603 then raise exception 'total %', a.total_amount; end if;
end $$;

rollback;

\echo 'marketplace_payments.sql: fee math OK'
