-- Staff tools for review moderation, site announcements, and clearing a
-- listing's 3D model URL. Hidden ratings no longer affect the public average.

alter table public.reviews
  add column if not exists hidden_at timestamptz,
  add column if not exists hidden_reason text;

alter table public.repairer_reviews
  add column if not exists hidden_at timestamptz,
  add column if not exists hidden_reason text;

create index if not exists reviews_hidden_at_idx on public.reviews (hidden_at);
create index if not exists repairer_reviews_hidden_at_idx on public.repairer_reviews (hidden_at);

create or replace function public.guard_review_moderation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.is_staff() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.hidden_at is not null or new.hidden_reason is not null then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    return new;
  end if;
  if new.hidden_at is distinct from old.hidden_at
     or new.hidden_reason is distinct from old.hidden_reason then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists reviews_guard_moderation on public.reviews;
create trigger reviews_guard_moderation
before insert or update on public.reviews
for each row execute function public.guard_review_moderation();

drop trigger if exists repairer_reviews_guard_moderation on public.repairer_reviews;
create trigger repairer_reviews_guard_moderation
before insert or update on public.repairer_reviews
for each row execute function public.guard_review_moderation();

drop policy if exists "Reviews are publicly readable" on public.reviews;
create policy "Reviews are publicly readable"
  on public.reviews for select
  to anon, authenticated
  using (
    hidden_at is null
    or (select public.is_staff())
    or user_id = (select auth.uid())
  );

drop policy if exists "Clients see reviews they wrote or received" on public.repairer_reviews;
create policy "Clients see reviews they wrote or received"
  on public.repairer_reviews for select
  to authenticated
  using (
    (select public.is_staff())
    or reviewer_id = (select auth.uid())
    or (hidden_at is null and repairer_id = (select auth.uid()))
  );

create or replace function public.list_repairers()
returns table (
  id uuid,
  first_name text,
  last_name text,
  avatar_url text,
  joined_at timestamptz,
  years_experience integer,
  city text,
  specialty text,
  rating numeric,
  rating_count integer,
  verified boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select
    u.id,
    u.first_name,
    u.last_name,
    u.avatar_url,
    u.created_at,
    p.years_experience,
    p.city,
    p.specialty,
    (
      select round(avg(r.stars)::numeric, 1)
      from public.repairer_reviews r
      where r.repairer_id = u.id and r.hidden_at is null
    ) as rating,
    (
      select count(*)::integer
      from public.repairer_reviews r
      where r.repairer_id = u.id and r.hidden_at is null
    ) as rating_count,
    p.verified
  from public.users u
  join public.repairer_profiles p on p.user_id = u.id
  where p.status = 'approved'
  order by rating desc nulls last, p.years_experience desc, u.created_at asc;
$$;

grant execute on function public.list_repairers() to anon, authenticated;

create table public.site_announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  status text not null default 'draft'
    check (status in ('draft', 'published', 'archived')),
  published_at timestamptz,
  expires_at timestamptz,
  created_by uuid references public.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint site_announcements_title_len check (char_length(btrim(title)) between 3 and 120),
  constraint site_announcements_body_len check (char_length(btrim(body)) between 8 and 2000)
);

create index site_announcements_status_idx on public.site_announcements (status, published_at desc);

create trigger site_announcements_set_updated_at
before update on public.site_announcements
for each row execute function public.set_updated_at();

alter table public.site_announcements enable row level security;

revoke all on table public.site_announcements from public, anon, authenticated;
grant select on table public.site_announcements to anon, authenticated;
grant select, insert, update, delete on table public.site_announcements to service_role;

create policy "Anyone can read a live announcement"
  on public.site_announcements for select
  to anon, authenticated
  using (
    (select public.is_staff())
    or (
      status = 'published'
      and (expires_at is null or expires_at > now())
    )
  );

create or replace function public.admin_set_review_hidden(
  p_kind text,
  p_review_id uuid,
  p_hidden boolean,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_kind not in ('shop', 'repairer') then
    raise exception 'bad_review_kind' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  if p_kind = 'shop' then
    update public.reviews
    set hidden_at = case when p_hidden then now() else null end,
        hidden_reason = case when p_hidden then clean_reason else null end
    where id = p_review_id;
  else
    update public.repairer_reviews
    set hidden_at = case when p_hidden then now() else null end,
        hidden_reason = case when p_hidden then clean_reason else null end
    where id = p_review_id;
  end if;

  if not found then
    raise exception 'review_not_found' using errcode = 'P0001';
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    case when p_hidden then 'review_hidden' else 'review_restored' end,
    case when p_kind = 'shop' then 'reviews' else 'repairer_reviews' end,
    p_review_id::text,
    jsonb_build_object('reason', clean_reason, 'kind', p_kind)
  );
end;
$$;

create or replace function public.admin_save_announcement(
  p_title text,
  p_body text,
  p_id uuid default null,
  p_expires_at timestamptz default null
)
returns public.site_announcements
language plpgsql
security definer
set search_path = public
as $$
declare
  item public.site_announcements;
  clean_title text := btrim(coalesce(p_title, ''));
  clean_body text := btrim(coalesce(p_body, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_title) < 3 or char_length(clean_body) < 8 then
    raise exception 'announcement_too_short' using errcode = 'P0001';
  end if;

  if p_id is null then
    insert into public.site_announcements (title, body, expires_at, created_by)
    values (clean_title, clean_body, p_expires_at, auth.uid())
    returning * into item;
  else
    update public.site_announcements
    set title = clean_title, body = clean_body, expires_at = p_expires_at
    where id = p_id
    returning * into item;
    if not found then
      raise exception 'announcement_not_found' using errcode = 'P0001';
    end if;
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'announcement_saved',
    'site_announcements',
    item.id::text,
    jsonb_build_object('title', item.title, 'status', item.status)
  );

  return item;
end;
$$;

create or replace function public.admin_set_announcement_status(
  p_id uuid,
  p_status text,
  p_reason text
)
returns public.site_announcements
language plpgsql
security definer
set search_path = public
as $$
declare
  item public.site_announcements;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_status not in ('draft', 'published', 'archived') then
    raise exception 'bad_announcement_status' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  update public.site_announcements
  set status = p_status,
      published_at = case
        when p_status = 'published' then coalesce(published_at, now())
        else published_at
      end
  where id = p_id
  returning * into item;

  if not found then
    raise exception 'announcement_not_found' using errcode = 'P0001';
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'announcement_status_changed',
    'site_announcements',
    p_id::text,
    jsonb_build_object('status', p_status, 'reason', clean_reason)
  );

  return item;
end;
$$;

create or replace function public.admin_clear_listing_model(
  p_listing_id uuid,
  p_reason text
)
returns public.laptops_for_sale
language plpgsql
security definer
set search_path = public
as $$
declare
  listing public.laptops_for_sale;
  clean_reason text := btrim(coalesce(p_reason, ''));
begin
  if not public.is_staff() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(clean_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  update public.laptops_for_sale
  set model_3d_url = null
  where id = p_listing_id
  returning * into listing;

  if not found then
    raise exception 'Listing not found';
  end if;

  insert into public.admin_audit_events (actor_id, action, target_table, target_id, detail)
  values (
    auth.uid(),
    'listing_model_cleared',
    'laptops_for_sale',
    p_listing_id::text,
    jsonb_build_object('reason', clean_reason)
  );

  return listing;
end;
$$;

revoke all on function public.guard_review_moderation() from public, anon, authenticated;
revoke all on function public.admin_set_review_hidden(text, uuid, boolean, text) from public, anon;
revoke all on function public.admin_save_announcement(text, text, uuid, timestamptz) from public, anon;
revoke all on function public.admin_set_announcement_status(uuid, text, text) from public, anon;
revoke all on function public.admin_clear_listing_model(uuid, text) from public, anon;

grant execute on function public.admin_set_review_hidden(text, uuid, boolean, text) to authenticated;
grant execute on function public.admin_save_announcement(text, text, uuid, timestamptz) to authenticated;
grant execute on function public.admin_set_announcement_status(uuid, text, text) to authenticated;
grant execute on function public.admin_clear_listing_model(uuid, text) to authenticated;
