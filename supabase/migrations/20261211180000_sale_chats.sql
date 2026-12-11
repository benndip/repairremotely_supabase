-- Buyer and seller talk on the platform. The same contact check used for
-- repairer chats rejects a phone number, email, link, or another way out.

create table public.sale_chats (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.users (id) on delete cascade,
  seller_id uuid not null references public.users (id) on delete cascade,
  laptop_id uuid references public.laptops_for_sale (id) on delete set null,
  created_at timestamptz not null default now(),
  constraint sale_chats_distinct check (buyer_id <> seller_id),
  constraint sale_chats_one unique (buyer_id, seller_id)
);

create index sale_chats_seller_id_idx on public.sale_chats (seller_id);

create table public.sale_messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references public.sale_chats (id) on delete cascade,
  sender_id uuid not null references public.users (id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now(),
  constraint sale_messages_body_check check (char_length(trim(body)) > 0 and char_length(body) <= 2000)
);

create index sale_messages_chat_id_idx on public.sale_messages (chat_id, created_at);

drop trigger if exists sale_messages_block_contact on public.sale_messages;
create trigger sale_messages_block_contact
before insert or update of body on public.sale_messages
for each row execute function public.reject_offplatform_contact();

create or replace function public.open_sale_chat(seller uuid, laptop uuid default null)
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
  if auth.uid() = seller then
    raise exception 'You cannot message yourself';
  end if;
  if not exists (select 1 from public.shops where user_id = seller)
     and not exists (
       select 1 from public.laptops_for_sale
       where user_id = seller and coalesce(is_available, false)
     ) then
    raise exception 'This seller is not available';
  end if;
  if laptop is not null and not exists (
    select 1 from public.laptops_for_sale
    where id = laptop and user_id = seller
  ) then
    raise exception 'This laptop is not available';
  end if;

  select id into cid
  from public.sale_chats
  where buyer_id = auth.uid()
    and seller_id = seller;

  if cid is null then
    insert into public.sale_chats (buyer_id, seller_id, laptop_id)
    values (auth.uid(), seller, laptop)
    returning id into cid;
  elsif laptop is not null then
    update public.sale_chats
    set laptop_id = laptop
    where id = cid;
  end if;

  return cid;
end;
$$;

create or replace function public.display_names(ids uuid[])
returns table (id uuid, first_name text, last_name text)
language sql
stable
security definer
set search_path = public
as $$
  select u.id, u.first_name, u.last_name
  from public.users u
  where auth.uid() is not null
    and u.id = any(ids);
$$;

alter table public.sale_chats enable row level security;
alter table public.sale_messages enable row level security;

create policy "Participants can see sale chats"
  on public.sale_chats for select
  to authenticated
  using (buyer_id = auth.uid() or seller_id = auth.uid() or public.is_staff());

create policy "Participants can see sale messages"
  on public.sale_messages for select
  to authenticated
  using (
    exists (
      select 1 from public.sale_chats c
      where c.id = chat_id
        and (c.buyer_id = auth.uid() or c.seller_id = auth.uid() or public.is_staff())
    )
  );

create policy "Participants send sale messages"
  on public.sale_messages for insert
  to authenticated
  with check (
    sender_id = auth.uid()
    and exists (
      select 1 from public.sale_chats c
      where c.id = chat_id
        and (c.buyer_id = auth.uid() or c.seller_id = auth.uid())
    )
  );

revoke all on table public.sale_chats from anon, authenticated;
revoke all on table public.sale_messages from anon, authenticated;
grant select on table public.sale_chats to authenticated;
grant select, insert on table public.sale_messages to authenticated;

revoke all on function public.open_sale_chat(uuid, uuid) from public;
revoke all on function public.display_names(uuid[]) from public;
grant execute on function public.open_sale_chat(uuid, uuid) to authenticated;
grant execute on function public.display_names(uuid[]) to authenticated;

-- A buyer must not be able to read another person's phone, email, or address.
drop policy if exists "Users are readable by authenticated users" on public.users;
create policy "Users can read their own row"
  on public.users for select
  to authenticated
  using ((id = auth.uid()) or public.is_staff());

-- Shop phone and email are not a way for buyers to reach the seller.
revoke select (phone, email) on table public.shops from anon, authenticated;

update public.shops
set about = replace(about, 'Message on WhatsApp to arrange a viewing.', 'Message the seller on Repair Remotely to arrange a viewing.')
where about ilike '%whatsapp%';

do $$
begin
  alter publication supabase_realtime add table public.sale_messages;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;

notify pgrst, 'reload schema';
