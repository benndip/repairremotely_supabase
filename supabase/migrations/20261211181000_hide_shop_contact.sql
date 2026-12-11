-- A table-level SELECT grant still exposes phone and email after a column
-- revoke. Replace it with a column grant that leaves those two out.

revoke select on table public.shops from anon, authenticated;

grant select (
  id,
  user_id,
  name,
  avatar_url,
  logo_url,
  shop_image_url,
  physical_address,
  longitude,
  latitude,
  town,
  quarter,
  about,
  created_at,
  updated_at
) on table public.shops to anon, authenticated;
