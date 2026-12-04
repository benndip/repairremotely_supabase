-- Rename public.profiles → public.users and create a shop on signup when requested.

-- 1. Rename table (FK references follow automatically)
alter table public.profiles rename to users;

-- 2. Rename indexes / constraints for clarity
alter index if exists profiles_pkey rename to users_pkey;
alter table public.users rename constraint profiles_email_key to users_email_key;
alter table public.users rename constraint profiles_phone_number_unique to users_phone_number_unique;
alter table public.users rename constraint profiles_id_fkey to users_id_fkey;

-- 3. Rename triggers on the users table
alter trigger profiles_set_updated_at on public.users rename to users_set_updated_at;
alter trigger profiles_prevent_privilege_escalation on public.users rename to users_prevent_privilege_escalation;

-- 4. Refresh helper functions to read from users
create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.users
    where id = auth.uid()
      and role in ('admin'::public.user_role, 'super-admin'::public.user_role)
  );
$$;

create or replace function public.current_user_role()
returns public.user_role
language sql
stable
security definer
set search_path = public
as $$
  select role
  from public.users
  where id = auth.uid();
$$;

create or replace function public.handle_user_email_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.email is distinct from old.email then
    update public.users
    set email = new.email
    where id = new.id;
  end if;
  return new;
end;
$$;

-- 5. On auth signup: insert users row, and optionally a shops row from metadata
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

  return new;
end;
$$;

-- 6. RLS policies: drop old names, recreate on users
drop policy if exists "Profiles are readable by authenticated users" on public.users;
drop policy if exists "Users can update their own profile" on public.users;

create policy "Users are readable by authenticated users"
  on public.users for select
  to authenticated
  using (true);

create policy "Users can update their own row"
  on public.users for update
  to authenticated
  using ((id = auth.uid()) or is_staff())
  with check ((id = auth.uid()) or is_staff());

comment on table public.users is 'Platform user. Password is stored in auth.users, not here.';
