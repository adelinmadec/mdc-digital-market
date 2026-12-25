-- MDC Digital Market — correctif de confidentialité des profils
-- À exécuter dans Supabase SQL Editor.
-- La migration des contacts avait réaccordé SELECT sur toute la table profiles à anon.
-- Ce correctif retire cet accès global et n'expose que les colonnes publiques autorisées,
-- uniquement pour les profils ayant explicitement activé contact_public.

revoke select on table public.profiles from anon;
revoke select on table public.profiles from public;

grant select (
  id,
  display_name,
  bio,
  avatar_url,
  website_url,
  contact_email,
  whatsapp_url,
  telegram_url,
  discord_url,
  instagram_url,
  facebook_url,
  linkedin_url,
  x_url,
  contact_public
) on table public.profiles to anon;

drop policy if exists "Public can view creators who publish contact" on public.profiles;
create policy "Public can view creators who publish contact"
  on public.profiles
  for select
  to anon
  using (contact_public = true);

-- L'accès authentifié complet reste soumis à la politique RLS
-- qui autorise chaque créateur à lire uniquement son propre profil.
grant select on table public.profiles to authenticated;
