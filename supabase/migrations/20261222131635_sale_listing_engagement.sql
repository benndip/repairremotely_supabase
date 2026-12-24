-- Listing analysis for computers for sale: unique views, likes, and shares.

alter table public.laptops_for_sale
  add column if not exists view_count integer not null default 0,
  add column if not exists like_count integer not null default 0,
  add column if not exists share_count integer not null default 0;

comment on column public.laptops_for_sale.view_count is
  'People who opened this listing. The seller''s own opens are not counted.';
comment on column public.laptops_for_sale.like_count is
  'People who liked this listing.';
comment on column public.laptops_for_sale.share_count is
  'People who shared this listing.';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'laptops_for_sale_view_count_nonnegative'
      and conrelid = 'public.laptops_for_sale'::regclass
  ) then
    alter table public.laptops_for_sale
      add constraint laptops_for_sale_view_count_nonnegative check (view_count >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'laptops_for_sale_like_count_nonnegative'
      and conrelid = 'public.laptops_for_sale'::regclass
  ) then
    alter table public.laptops_for_sale
      add constraint laptops_for_sale_like_count_nonnegative check (like_count >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'laptops_for_sale_share_count_nonnegative'
      and conrelid = 'public.laptops_for_sale'::regclass
  ) then
    alter table public.laptops_for_sale
      add constraint laptops_for_sale_share_count_nonnegative check (share_count >= 0);
  end if;
end $$;

create table if not exists public.sale_listing_views (
  listing_id uuid not null references public.laptops_for_sale (id) on delete cascade,
  actor_key text not null,
  user_id uuid references public.users (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (listing_id, actor_key),
  constraint sale_listing_views_actor_key_format check (actor_key ~ '^(u|g):[0-9a-f-]{36}$')
);

create table if not exists public.sale_listing_likes (
  listing_id uuid not null references public.laptops_for_sale (id) on delete cascade,
  actor_key text not null,
  user_id uuid references public.users (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (listing_id, actor_key),
  constraint sale_listing_likes_actor_key_format check (actor_key ~ '^(u|g):[0-9a-f-]{36}$')
);

create table if not exists public.sale_listing_shares (
  listing_id uuid not null references public.laptops_for_sale (id) on delete cascade,
  actor_key text not null,
  user_id uuid references public.users (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (listing_id, actor_key),
  constraint sale_listing_shares_actor_key_format check (actor_key ~ '^(u|g):[0-9a-f-]{36}$')
);

create index if not exists sale_listing_views_user_id_idx on public.sale_listing_views (user_id);
create index if not exists sale_listing_likes_user_id_idx on public.sale_listing_likes (user_id);
create index if not exists sale_listing_shares_user_id_idx on public.sale_listing_shares (user_id);
create index if not exists sale_listing_likes_actor_key_idx on public.sale_listing_likes (actor_key);

alter table public.sale_listing_views enable row level security;
alter table public.sale_listing_likes enable row level security;
alter table public.sale_listing_shares enable row level security;

revoke all on table public.sale_listing_views from public, anon, authenticated;
revoke all on table public.sale_listing_likes from public, anon, authenticated;
revoke all on table public.sale_listing_shares from public, anon, authenticated;

create or replace function public.sale_listing_actor_key(p_visitor_id text)
returns text
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  visitor text;
begin
  if (select auth.uid()) is not null then
    return 'u:' || (select auth.uid())::text;
  end if;
  visitor := lower(trim(coalesce(p_visitor_id, '')));
  if visitor !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then
    raise exception 'A visitor id is required';
  end if;
  return 'g:' || visitor;
end;
$$;

create or replace function public.protect_sale_listing_counts()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.view_count := 0;
    new.like_count := 0;
    new.share_count := 0;
    return new;
  end if;
  if current_setting('app.sale_engagement', true) is distinct from '1' then
    new.view_count := old.view_count;
    new.like_count := old.like_count;
    new.share_count := old.share_count;
  end if;
  return new;
end;
$$;

drop trigger if exists laptops_for_sale_protect_counts on public.laptops_for_sale;
create trigger laptops_for_sale_protect_counts
before insert or update on public.laptops_for_sale
for each row execute function public.protect_sale_listing_counts();

create or replace function public.record_sale_listing_view(p_listing_id uuid, p_visitor_id text default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  listing public.laptops_for_sale;
  actor text;
  inserted integer;
begin
  select * into listing
  from public.laptops_for_sale
  where id = p_listing_id
  for update;
  if not found or listing.is_available is not true then
    raise exception 'Listing not found';
  end if;
  if (select auth.uid()) is not null and listing.user_id = (select auth.uid()) then
    return listing.view_count;
  end if;

  actor := public.sale_listing_actor_key(p_visitor_id);
  insert into public.sale_listing_views (listing_id, actor_key, user_id)
  values (p_listing_id, actor, (select auth.uid()))
  on conflict do nothing;
  get diagnostics inserted = row_count;

  if inserted > 0 then
    perform set_config('app.sale_engagement', '1', true);
    update public.laptops_for_sale
    set view_count = view_count + 1
    where id = p_listing_id
    returning view_count into listing.view_count;
  end if;
  return listing.view_count;
end;
$$;

create or replace function public.record_sale_listing_share(p_listing_id uuid, p_visitor_id text default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  listing public.laptops_for_sale;
  actor text;
  inserted integer;
begin
  select * into listing
  from public.laptops_for_sale
  where id = p_listing_id
  for update;
  if not found or listing.is_available is not true then
    raise exception 'Listing not found';
  end if;
  if (select auth.uid()) is not null and listing.user_id = (select auth.uid()) then
    return listing.share_count;
  end if;

  actor := public.sale_listing_actor_key(p_visitor_id);
  insert into public.sale_listing_shares (listing_id, actor_key, user_id)
  values (p_listing_id, actor, (select auth.uid()))
  on conflict do nothing;
  get diagnostics inserted = row_count;

  if inserted > 0 then
    perform set_config('app.sale_engagement', '1', true);
    update public.laptops_for_sale
    set share_count = share_count + 1
    where id = p_listing_id
    returning share_count into listing.share_count;
  end if;
  return listing.share_count;
end;
$$;

create or replace function public.toggle_sale_listing_like(p_listing_id uuid, p_visitor_id text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  listing public.laptops_for_sale;
  actor text;
  liked boolean;
begin
  select * into listing
  from public.laptops_for_sale
  where id = p_listing_id
  for update;
  if not found or listing.is_available is not true then
    raise exception 'Listing not found';
  end if;

  actor := public.sale_listing_actor_key(p_visitor_id);
  if exists (
    select 1 from public.sale_listing_likes
    where listing_id = p_listing_id and actor_key = actor
  ) then
    delete from public.sale_listing_likes
    where listing_id = p_listing_id and actor_key = actor;
    liked := false;
    perform set_config('app.sale_engagement', '1', true);
    update public.laptops_for_sale
    set like_count = greatest(like_count - 1, 0)
    where id = p_listing_id
    returning like_count into listing.like_count;
  else
    insert into public.sale_listing_likes (listing_id, actor_key, user_id)
    values (p_listing_id, actor, (select auth.uid()));
    liked := true;
    perform set_config('app.sale_engagement', '1', true);
    update public.laptops_for_sale
    set like_count = like_count + 1
    where id = p_listing_id
    returning like_count into listing.like_count;
  end if;

  return jsonb_build_object('liked', liked, 'like_count', listing.like_count);
end;
$$;

create or replace function public.list_sale_listing_likes(p_visitor_id text default null)
returns setof uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor text;
begin
  actor := public.sale_listing_actor_key(p_visitor_id);
  return query
    select likes.listing_id
    from public.sale_listing_likes likes
    join public.laptops_for_sale listing on listing.id = likes.listing_id
    where likes.actor_key = actor
      and listing.is_available;
end;
$$;

revoke all on function public.sale_listing_actor_key(text) from public, anon, authenticated;
revoke all on function public.protect_sale_listing_counts() from public, anon, authenticated;
revoke all on function public.record_sale_listing_view(uuid, text) from public;
revoke all on function public.record_sale_listing_share(uuid, text) from public;
revoke all on function public.toggle_sale_listing_like(uuid, text) from public;
revoke all on function public.list_sale_listing_likes(text) from public;

grant execute on function public.record_sale_listing_view(uuid, text) to anon, authenticated;
grant execute on function public.record_sale_listing_share(uuid, text) to anon, authenticated;
grant execute on function public.toggle_sale_listing_like(uuid, text) to anon, authenticated;
grant execute on function public.list_sale_listing_likes(text) to anon, authenticated;

notify pgrst, 'reload schema';
