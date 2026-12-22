-- Seller condition grades for computers listed for sale.
-- Keep laptops_for_sale.condition as the coarse new/used enum.

alter table public.laptops_for_sale
  add column if not exists condition_grade text;

comment on column public.laptops_for_sale.condition_grade is
  'Seller grade shown on the listing: Brand New, Like New, Excellent, Good, or Fair.';

update public.laptops_for_sale
set condition_grade = case lower(trim(coalesce(
  nullif(condition_grade, ''),
  (regexp_match(description, '(?n)^Condition:[[:space:]]*(.*)$'))[1],
  ''
)))
  when 'brand new' then 'Brand New'
  when 'like new' then 'Like New'
  when 'excellent' then 'Excellent'
  when 'good' then 'Good'
  when 'fair' then 'Fair'
  when 'worn' then 'Fair'
  else case
    when condition = 'new' then 'Like New'
    else 'Good'
  end
end
where condition_grade is null
   or condition_grade not in ('Brand New', 'Like New', 'Excellent', 'Good', 'Fair');

alter table public.laptops_for_sale
  alter column condition_grade set default 'Good',
  alter column condition_grade set not null;

alter table public.laptops_for_sale
  drop constraint if exists laptops_for_sale_condition_grade_check;

alter table public.laptops_for_sale
  add constraint laptops_for_sale_condition_grade_check
  check (condition_grade in ('Brand New', 'Like New', 'Excellent', 'Good', 'Fair'));

create index if not exists laptops_for_sale_condition_grade_idx
  on public.laptops_for_sale (condition_grade);

notify pgrst, 'reload schema';
