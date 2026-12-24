-- MDC Digital Market — aperçus publics des produits, ZIP privés et contacts limités
-- À exécuter une seule fois dans Supabase > SQL Editor.
-- Les images de présentation sont publiques ; les archives ZIP restent dans le bucket privé.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'mdc-product-previews',
  'mdc-product-previews',
  true,
  5242880,
  array['image/png','image/jpeg','image/webp','image/svg+xml']
)
on conflict (id) do update
set public = true,
    file_size_limit = 5242880,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Creators upload public product previews" on storage.objects;
create policy "Creators upload public product previews"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'mdc-product-previews'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Creators update public product previews" on storage.objects;
create policy "Creators update public product previews"
on storage.objects for update to authenticated
using (
  bucket_id = 'mdc-product-previews'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'mdc-product-previews'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Creators delete public product previews" on storage.objects;
create policy "Creators delete public product previews"
on storage.objects for delete to authenticated
using (
  bucket_id = 'mdc-product-previews'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Les visiteurs anonymes ne doivent jamais lire les colonnes privées du profil.
-- Ils ne peuvent lire que l'identité publique et les coordonnées explicitement publiées.
revoke select on table public.profiles from anon;
revoke select on table public.profiles from public;
grant select (
  id, display_name, contact_email, whatsapp_url, telegram_url, discord_url,
  instagram_url, facebook_url, linkedin_url, x_url, contact_public
) on table public.profiles to anon;

-- Les utilisateurs connectés gardent l'accès nécessaire à leur propre profil,
-- sous le contrôle des politiques RLS existantes.
grant select on table public.profiles to authenticated;

drop policy if exists "Public can view creators who publish contact" on public.profiles;
create policy "Public can view creators who publish contact"
on public.profiles for select to anon
using (contact_public = true);

