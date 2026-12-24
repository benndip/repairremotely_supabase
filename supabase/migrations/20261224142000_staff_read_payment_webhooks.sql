-- Staff reconciliation needs to read provider webhook events.
-- The table already has a staff-only select policy, but authenticated
-- never received SELECT, so the admin portal cannot load the rows.

grant select on table public.payment_webhook_events to authenticated;
