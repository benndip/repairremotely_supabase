-- Keep the written grade and the rest of the sell form with the laptop,
-- and store the photos the seller attaches.

alter table public.shops
  add column if not exists about text;

comment on column public.shops.about is
  'Short description the seller writes when the shop is opened.';

alter table public.laptops_for_sale
  add column if not exists description text,
  add column if not exists image_one text,
  add column if not exists image_two text,
  add column if not exists image_three text,
  add column if not exists image_four text;

comment on column public.laptops_for_sale.description is
  'Specs and condition written by the seller. The condition column stays the new/used enum.';

notify pgrst, 'reload schema';
