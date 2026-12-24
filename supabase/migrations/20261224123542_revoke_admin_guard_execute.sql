-- Trigger helpers are not a public API. Keep them off the Data API.
revoke all on function public.guard_user_admin_fields() from public, anon, authenticated;
revoke all on function public.guard_kyc_review() from public, anon, authenticated;
