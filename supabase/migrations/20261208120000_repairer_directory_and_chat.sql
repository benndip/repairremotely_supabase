-- Repairers apply during signup, stay hidden until an admin approves them,
-- then appear in Call a repairer with a rating, experience, and a chat.

create type public.repairer_application_status as enum ('pending', 'approved', 'rejected');

create table public.repairer_profiles (
  user_id uuid primary key references public.users (id) on delete cascade,
  years_experience integer not null,
  city text,
  specialty text,
  status public.repairer_application_status not null default 'pending',
  reviewed_at timestamptz,
  reviewed_by uuid references public.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint repairer_profiles_years_check check (years_experience >= 0 and years_experience <= 60)
);

create trigger repairer_profiles_set_updated_at
before update on public.repairer_profiles
for each row execute function public.set_updated_at();

create table public.repairer_reviews (
  id uuid primary key default gen_random_uuid(),
  repairer_id uuid not null references public.users (id) on delete cascade,
  reviewer_id uuid not null references public.users (id) on delete cascade,
  stars integer not null,
  created_at timestamptz not null default now(),
  constraint repairer_reviews_stars_check check (stars between 1 and 5),
  constraint repairer_reviews_not_self check (repairer_id <> reviewer_id),
  constraint repairer_reviews_one_per_client unique (repairer_id, reviewer_id)
);

create table public.repairer_chats (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.users (id) on delete cascade,
  repairer_id uuid not null references public.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint repairer_chats_distinct check (client_id <> repairer_id),
  constraint repairer_chats_one unique (client_id, repairer_id)
);

create index repairer_chats_repairer_id_idx on public.repairer_chats (repairer_id);

create table public.repairer_messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references public.repairer_chats (id) on delete cascade,
  sender_id uuid not null references public.users (id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now(),
  constraint repairer_messages_body_check check (char_length(trim(body)) > 0 and char_length(body) <= 2000)
);

create index repairer_messages_chat_id_idx on public.repairer_messages (chat_id, created_at);

-- Signup can also open a pending repairer application from user metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_phone text;
  v_shop_name text;
  v_shop_phone text;
  v_shop_town text;
  v_years_text text;
  v_years integer;
begin
  v_phone := coalesce(
    nullif(trim(coalesce(new.raw_user_meta_data->>'phone_number', '')), ''),
    nullif(trim(coalesce(new.raw_user_meta_data->>'phone', '')), ''),
    new.phone
  );

  insert into public.users (id, email, first_name, last_name, phone_number, role)
  values (
    new.id,
    new.email,
    nullif(trim(coalesce(new.raw_user_meta_data->>'first_name', '')), ''),
    nullif(trim(coalesce(new.raw_user_meta_data->>'last_name', '')), ''),
    v_phone,
    'user'
  );

  if coalesce(new.raw_user_meta_data->>'open_shop', '') in ('true', 'yes', '1') then
    v_shop_name := nullif(trim(coalesce(new.raw_user_meta_data->>'shop_name', '')), '');
    if v_shop_name is not null then
      v_shop_phone := coalesce(
        nullif(trim(coalesce(new.raw_user_meta_data->>'shop_phone', '')), ''),
        v_phone
      );
      v_shop_town := nullif(trim(coalesce(new.raw_user_meta_data->>'shop_town', '')), '');

      insert into public.shops (user_id, name, email, phone, town)
      values (new.id, v_shop_name, new.email, v_shop_phone, v_shop_town);
    end if;
  end if;

  if coalesce(new.raw_user_meta_data->>'apply_repairer', '') in ('true', 'yes', '1') then
    v_years_text := trim(coalesce(new.raw_user_meta_data->>'repairer_years', ''));
    if v_years_text ~ '^[0-9]{1,2}$' then
      v_years := v_years_text::integer;
      if v_years <= 60 and nullif(trim(coalesce(new.raw_user_meta_data->>'repairer_city', '')), '') is not null then
        insert into public.repairer_profiles (user_id, years_experience, city, specialty, status)
        values (
          new.id,
          v_years,
          trim(new.raw_user_meta_data->>'repairer_city'),
          nullif(trim(coalesce(new.raw_user_meta_data->>'repairer_specialty', '')), ''),
          'pending'
        );
      end if;
    end if;
  end if;

  return new;
end;
$$;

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
  rating_count integer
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
      where r.repairer_id = u.id
    ),
    (
      select count(*)::integer
      from public.repairer_reviews r
      where r.repairer_id = u.id
    )
  from public.users u
  join public.repairer_profiles p on p.user_id = u.id
  where p.status = 'approved'
  order by 9 desc nulls last, p.years_experience desc, u.created_at asc;
$$;

create or replace function public.apply_as_repairer(
  years_experience integer,
  city text,
  specialty text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  if years_experience is null or years_experience < 0 or years_experience > 60 then
    raise exception 'Enter years of experience between 0 and 60';
  end if;
  if nullif(trim(coalesce(city, '')), '') is null then
    raise exception 'Enter your city';
  end if;

  insert into public.repairer_profiles as p (user_id, years_experience, city, specialty, status)
  values (
    auth.uid(),
    years_experience,
    trim(city),
    nullif(trim(coalesce(specialty, '')), ''),
    'pending'
  )
  on conflict (user_id) do update
    set years_experience = excluded.years_experience,
        city = excluded.city,
        specialty = excluded.specialty,
        status = 'pending',
        reviewed_at = null,
        reviewed_by = null
  where p.status <> 'approved';
end;
$$;

create or replace function public.list_repairer_applications()
returns table (
  user_id uuid,
  first_name text,
  last_name text,
  email text,
  phone_number text,
  years_experience integer,
  city text,
  specialty text,
  status text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'Only admins can review repairers';
  end if;

  return query
  select
    u.id,
    u.first_name,
    u.last_name,
    u.email,
    u.phone_number,
    p.years_experience,
    p.city,
    p.specialty,
    p.status::text,
    p.created_at
  from public.repairer_profiles p
  join public.users u on u.id = p.user_id
  where p.status = 'pending'
  order by p.created_at asc;
end;
$$;

create or replace function public.review_repairer(target_id uuid, decision text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'Only admins can review repairers';
  end if;
  if decision not in ('approved', 'rejected') then
    raise exception 'Decision must be approved or rejected';
  end if;

  update public.repairer_profiles
  set status = decision::public.repairer_application_status,
      reviewed_at = now(),
      reviewed_by = auth.uid()
  where user_id = target_id;

  if not found then
    raise exception 'No repairer application';
  end if;

  if decision = 'approved' then
    update public.users
    set role = 'repairer'
    where id = target_id
      and role = 'user';
  else
    update public.users
    set role = 'user'
    where id = target_id
      and role = 'repairer';
  end if;
end;
$$;

create or replace function public.open_repairer_chat(target_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  if auth.uid() = target_id then
    raise exception 'You cannot chat with yourself';
  end if;
  if not exists (
    select 1
    from public.repairer_profiles
    where user_id = target_id
      and status = 'approved'
  ) then
    raise exception 'This repairer is not available';
  end if;

  select id into cid
  from public.repairer_chats
  where client_id = auth.uid()
    and repairer_id = target_id;

  if cid is null then
    insert into public.repairer_chats (client_id, repairer_id)
    values (auth.uid(), target_id)
    returning id into cid;
  end if;

  return cid;
end;
$$;

alter table public.repairer_profiles enable row level security;
alter table public.repairer_reviews enable row level security;
alter table public.repairer_chats enable row level security;
alter table public.repairer_messages enable row level security;

create policy "Users see their own repairer application"
  on public.repairer_profiles for select
  to authenticated
  using (user_id = auth.uid() or public.is_staff());

create policy "Clients see reviews they wrote or received"
  on public.repairer_reviews for select
  to authenticated
  using (reviewer_id = auth.uid() or repairer_id = auth.uid() or public.is_staff());

create policy "Clients rate an approved repairer once"
  on public.repairer_reviews for insert
  to authenticated
  with check (
    reviewer_id = auth.uid()
    and reviewer_id <> repairer_id
    and exists (
      select 1 from public.repairer_profiles p
      where p.user_id = repairer_id
        and p.status = 'approved'
    )
  );

create policy "Clients can change their own rating"
  on public.repairer_reviews for update
  to authenticated
  using (reviewer_id = auth.uid())
  with check (reviewer_id = auth.uid() and stars between 1 and 5);

create policy "Participants can see their chats"
  on public.repairer_chats for select
  to authenticated
  using (client_id = auth.uid() or repairer_id = auth.uid() or public.is_staff());

create policy "Participants can see messages"
  on public.repairer_messages for select
  to authenticated
  using (
    exists (
      select 1 from public.repairer_chats c
      where c.id = chat_id
        and (c.client_id = auth.uid() or c.repairer_id = auth.uid() or public.is_staff())
    )
  );

create policy "Participants send messages"
  on public.repairer_messages for insert
  to authenticated
  with check (
    sender_id = auth.uid()
    and char_length(trim(body)) > 0
    and exists (
      select 1 from public.repairer_chats c
      where c.id = chat_id
        and (c.client_id = auth.uid() or c.repairer_id = auth.uid())
    )
  );

revoke all on table public.repairer_profiles from anon, authenticated;
revoke all on table public.repairer_reviews from anon, authenticated;
revoke all on table public.repairer_chats from anon, authenticated;
revoke all on table public.repairer_messages from anon, authenticated;

grant select on table public.repairer_profiles to authenticated;
grant select, insert, update on table public.repairer_reviews to authenticated;
grant select on table public.repairer_chats to authenticated;
grant select, insert on table public.repairer_messages to authenticated;

revoke all on function public.list_repairers() from public;
revoke all on function public.apply_as_repairer(integer, text, text) from public;
revoke all on function public.list_repairer_applications() from public;
revoke all on function public.review_repairer(uuid, text) from public;
revoke all on function public.open_repairer_chat(uuid) from public;

grant execute on function public.list_repairers() to anon, authenticated;
grant execute on function public.apply_as_repairer(integer, text, text) to authenticated;
grant execute on function public.list_repairer_applications() to authenticated;
grant execute on function public.review_repairer(uuid, text) to authenticated;
grant execute on function public.open_repairer_chat(uuid) to authenticated;

do $$
begin
  alter publication supabase_realtime add table public.repairer_messages;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;
