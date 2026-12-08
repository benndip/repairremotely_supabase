-- Stop repairer chats from carrying a phone number, email, link, or another
-- way to continue the conversation outside the app. The row is rejected, so
-- the other person never receives it and nothing is stored for the sender.

create or replace function public.message_shares_contact(body text)
returns boolean
language plpgsql
immutable
set search_path = public
as $$
declare
  s text;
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

  if s ~ '(zero|zéro|oh|one|two|three|four|five|six|seven|eight|nine|un|une|deux|trois|quatre|cinq|sept|huit|neuf)([[:space:]]+(zero|zéro|oh|one|two|three|four|five|six|seven|eight|nine|un|une|deux|trois|quatre|cinq|sept|huit|neuf)){7,}' then
    return true;
  end if;

  -- Join digits that are only split by spaces or punctuation, then look for a phone-length run.
  s := regexp_replace(s, '(?<=[0-9])[ ()./-]+(?=[0-9])', '', 'g');
  if s ~ '(^|[^0-9])[0-9]{8,15}([^0-9]|$)' then
    return true;
  end if;

  return false;
end;
$$;

create or replace function public.reject_offplatform_contact()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.message_shares_contact(new.body) then
    raise exception 'contact_not_allowed'
      using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists repairer_messages_block_contact on public.repairer_messages;
create trigger repairer_messages_block_contact
before insert or update of body on public.repairer_messages
for each row execute function public.reject_offplatform_contact();

delete from public.repairer_messages
where public.message_shares_contact(body);

revoke all on function public.message_shares_contact(text) from public, anon, authenticated;
revoke all on function public.reject_offplatform_contact() from public, anon, authenticated;
