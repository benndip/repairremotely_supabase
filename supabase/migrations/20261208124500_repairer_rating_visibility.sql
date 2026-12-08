-- Rating inserts check that the repairer is approved. That check has to ignore
-- row security, because clients cannot read another person's repairer_profiles row.

create or replace function public.is_approved_repairer(target_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.repairer_profiles
    where user_id = target_id
      and status = 'approved'
  );
$$;

revoke all on function public.is_approved_repairer(uuid) from public;
grant execute on function public.is_approved_repairer(uuid) to authenticated;

drop policy if exists "Clients rate an approved repairer once" on public.repairer_reviews;
create policy "Clients rate an approved repairer once"
  on public.repairer_reviews for insert
  to authenticated
  with check (
    reviewer_id = auth.uid()
    and reviewer_id <> repairer_id
    and public.is_approved_repairer(repairer_id)
  );
