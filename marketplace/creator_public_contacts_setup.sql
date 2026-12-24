-- MDC Digital Market — moyens de contact publics facultatifs des créateurs
-- À exécuter une seule fois dans Supabase > SQL Editor.
-- Les coordonnées restent privées tant que le créateur n'active pas contact_public.

alter table public.profiles
  add column if not exists contact_email text not null default '',
  add column if not exists whatsapp_url text not null default '',
  add column if not exists telegram_url text not null default '',
  add column if not exists discord_url text not null default '',
  add column if not exists instagram_url text not null default '',
  add column if not exists facebook_url text not null default '',
  add column if not exists linkedin_url text not null default '',
  add column if not exists x_url text not null default '',
  add column if not exists contact_public boolean not null default false;

alter table public.profiles
  drop constraint if exists profiles_contact_email_length,
  drop constraint if exists profiles_contact_urls_length;

alter table public.profiles
  add constraint profiles_contact_email_length check (char_length(contact_email) <= 254),
  add constraint profiles_contact_urls_length check (
    char_length(whatsapp_url) <= 500 and char_length(telegram_url) <= 500 and
    char_length(discord_url) <= 500 and char_length(instagram_url) <= 500 and
    char_length(facebook_url) <= 500 and char_length(linkedin_url) <= 500 and
    char_length(x_url) <= 500
  );

grant select on public.profiles to anon, authenticated;
grant update (contact_email, whatsapp_url, telegram_url, discord_url, instagram_url,
  facebook_url, linkedin_url, x_url, contact_public) on public.profiles to authenticated;

drop policy if exists "Public can view creators who publish contact" on public.profiles;
create policy "Public can view creators who publish contact"
  on public.profiles for select to anon, authenticated
  using (contact_public = true);

-- Le créateur conserve aussi sa lecture privée, même si ses coordonnées ne sont pas publiques.
