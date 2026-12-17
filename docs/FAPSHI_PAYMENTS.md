# Fapshi marketplace payments (Repair Remotely)

Backend lives in this repo. Frontend: `Vue/repairremotely`.

## Money model

Seller lists price **P**. Buyer pays:

`total = P + round(3% of P) + delivery`

| Slice | Who |
| --- | --- |
| `round(3% of P)` | Buyer surcharge covering Fapshi’s gateway fee (simple markup; tiny shortfall absorbed by platform) |
| `5% of P` (configurable) | Platform commission (snapshotted on the order) |
| `P − 5%` | Vendor **pending** until admin inspection approval, then **available** |

Collections stay in the Fapshi **collection** service. Payouts use a separate **payout** service (fund manually in the Fapshi dashboard).

## Order flow

1. Buyer → `create_buy_request` → status `pending`
2. Admin → `confirm_purchase_availability` → `awaiting_payment`
3. Buyer → Edge Function `fapshi-initiate-payment` → Fapshi hosted checkout link
4. Webhook `fapshi-webhook` and/or `fapshi-verify-payment` → `confirm_payment_success` → vendor pending + commission + inspection row
5. Admin → `review_computer_inspection` approve → pending → available
6. Vendor → `fapshi-request-withdrawal` → payout (or `awaiting_funds` if payout balance low)

## Edge Functions

| Function | JWT | Purpose |
| --- | --- | --- |
| `fapshi-initiate-payment` | yes | Initiate Pay |
| `fapshi-verify-payment` | yes | Poll/confirm status |
| `fapshi-webhook` | **no** (uses `x-wh-secret`) | Async notifications |
| `fapshi-request-withdrawal` | yes | Vendor payout |

## Secrets (Dashboard → Edge Functions → Secrets)

Do **not** put these in the Vue `VITE_*` env. Hosted functions already receive `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` automatically — you normally do **not** need to paste the service role yourself.

```bash
# From this repo:
npx supabase secrets set \
  FAPSHI_ENVIRONMENT=sandbox \
  FAPSHI_COLLECTION_API_USER=your_collection_api_user \
  FAPSHI_COLLECTION_API_KEY=FAK_TEST_... \
  FAPSHI_PAYOUT_API_USER=your_payout_api_user \
  FAPSHI_PAYOUT_API_KEY=FAK_TEST_... \
  FAPSHI_WEBHOOK_SECRET=long_random_secret \
  FAPSHI_PAYMENT_REDIRECT_URL=https://your-frontend/order \
  --project-ref baerfogfstmxwohgbzrb
```

Optional aliases: `FAPSHI_API_USER` / `FAPSHI_API_KEY` fall back for collections only.

On the Fapshi dashboard:

1. Create **two** services: collections + payouts (payout-enabled service cannot collect).
2. Set webhook URL to  
   `https://baerfogfstmxwohgbzrb.supabase.co/functions/v1/fapshi-webhook`  
   with the same `FAPSHI_WEBHOOK_SECRET` as `x-wh-secret`.
3. Whitelist Supabase Edge egress IPs if you enable IP allowlisting for create endpoints.

## Deploy

```bash
cd /Users/benndip/Desktop/AllProjects/Supabase/SoftwareDoctors

# Schema
npx supabase db push --remote --yes
npx supabase migration list --remote

# Functions
npx supabase functions deploy fapshi-initiate-payment --project-ref baerfogfstmxwohgbzrb
npx supabase functions deploy fapshi-verify-payment --project-ref baerfogfstmxwohgbzrb
npx supabase functions deploy fapshi-webhook --project-ref baerfogfstmxwohgbzrb
npx supabase functions deploy fapshi-request-withdrawal --project-ref baerfogfstmxwohgbzrb
```

## Local tests

```bash
npx supabase db reset --yes
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -f tests/marketplace_payments.sql
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -v ON_ERROR_STOP=1 -f tests/marketplace_wallet_flow.sql
```

## Frontend wiring (Vue)

Replace the simulated `PaymentPortal` with:

1. `supabase.rpc('create_buy_request', …)`
2. Admin UI calling `list_pending_buy_requests` / `confirm_purchase_availability`
3. `fetch(`${SUPABASE_URL}/functions/v1/fapshi-initiate-payment`, { body: { purchaseId } })` → redirect to `link`
4. On return, call `fapshi-verify-payment` (do not trust redirect alone)
5. Admin inspections: `list_pending_inspections` / `review_computer_inspection`
6. Vendor withdrawals: `fapshi-request-withdrawal`

## Production checklist

- [ ] Sandbox end-to-end payment + webhook + verify
- [ ] Sandbox payout + insufficient balance → `awaiting_funds` → fund → retry
- [ ] Live collection credentials only after sandbox OK
- [ ] Email Fapshi to enable **live** payouts on the payout service API user
- [ ] Confirm commission % in `platform_settings`
- [ ] Remove any `VITE_SUPABASE_SERVICE_ROLE_KEY` from the frontend `.env`
