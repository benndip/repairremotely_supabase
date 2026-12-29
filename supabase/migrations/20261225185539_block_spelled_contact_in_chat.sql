-- Block chat messages that spell a phone number out, including lists such as
-- "six,seven,six,four". The earlier check only caught eight digit words in a row
-- separated by spaces.

create or replace function public.message_shares_contact(body text)
returns boolean
language plpgsql
immutable
set search_path = public
as $$
declare
  s text;
  spoken text;
  tok text;
  run int := 0;
  best int := 0;
  spoken_count int := 0;
  other_count int := 0;
begin
  if body is null or length(trim(body)) = 0 then
    return false;
  end if;

  s := lower(body);
  s := regexp_replace(s, '[[:space:]]*(\(at\)|\[at\]|\{at\}| at )[[:space:]]*', '@', 'gi');
  s := regexp_replace(s, '[[:space:]]*(\(dot\)|\[dot\]|\{dot\}| dot )[[:space:]]*', '.', 'gi');

  if s ~ '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}' then
    return true;
  end if;

  if s ~ '(https?://|www\.|mailto:|tel:|wa\.me|t\.me|bit\.ly|tinyurl\.com|chat\.whatsapp)' then
    return true;
  end if;

  if s ~ '(^|[^a-z0-9])[a-z0-9-]+\.(com|net|org|cm|io|me|fr|co|app|info|biz|shop|online|site|link|ly|gg)([^a-z0-9]|$)' then
    return true;
  end if;

  if s ~ '(^|[^a-z0-9])(whats[[:space:]]*app|whatsapp|telegram|instagram|snapchat|viber|skype|discord|tiktok|facebook|messenger|imo)([^a-z0-9]|$)' then
    return true;
  end if;

  if s ~ '(my number|phone number|call me|text me|email me|my e-?mail|my mail|mon num[eé]ro|mon t[eé]l[eé]phone|appelle[- ]moi|ecris[- ]moi|écris[- ]moi|contact me|num[eé]ro de t[eé]l|envoie[- ]moi un mail|mon adresse mail)' then
    return true;
  end if;

  spoken := regexp_replace(s, '[^a-z0-9àâäéèêëïîôùûüç]+', ' ', 'gi');
  spoken := trim(spoken);
  if spoken <> '' then
    foreach tok in array regexp_split_to_array(spoken, '[[:space:]]+')
    loop
      if tok in (
        'zero', 'zéro', 'oh', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine',
        'un', 'une', 'deux', 'trois', 'quatre', 'cinq', 'sept', 'huit', 'neuf'
      ) or tok ~ '^[0-9]$' then
        run := run + 1;
        spoken_count := spoken_count + 1;
        if run > best then
          best := run;
        end if;
      elsif tok in ('and', 'et') and run > 0 then
        null;
      else
        run := 0;
        other_count := other_count + 1;
      end if;
    end loop;
  end if;

  if best >= 5 or (spoken_count >= 4 and other_count = 0) then
    return true;
  end if;

  -- Join digits that are only split by spaces or punctuation, then look for a phone-length run.
  s := regexp_replace(s, '(?<=[0-9])[ (),./-]+(?=[0-9])', '', 'g');
  if s ~ '(^|[^0-9])[0-9]{8,15}([^0-9]|$)' then
    return true;
  end if;

  return false;
end;
$$;

revoke all on function public.message_shares_contact(text) from public, anon, authenticated;
