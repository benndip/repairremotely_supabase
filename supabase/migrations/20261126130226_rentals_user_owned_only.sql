-- Laptops for rent are listed by individual users only.
-- Shops may sell computers (laptops_for_sale.shop_id) but must not rent them out.

comment on table public.laptops_for_rent is
  'ComputerOnRent listings. Owned by a user (profiles); shops cannot rent out laptops.';

drop index if exists public.laptops_for_rent_shop_id_idx;

alter table public.laptops_for_rent
  drop constraint if exists laptops_for_rent_shop_id_fkey;

alter table public.laptops_for_rent
  drop column if exists shop_id;
