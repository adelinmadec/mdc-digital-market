-- MDC Digital Market — accès de modération aux soumissions privées
-- À exécuter dans Supabase SQL Editor après admin_moderation_setup.sql.
-- Autorise uniquement les administrateurs à lire les ZIP privés et les profils
-- nécessaires à l'examen des soumissions. Aucun accès public n'est ajouté.

drop policy if exists "Marketplace admins can read private product submissions" on storage.objects;
create policy "Marketplace admins can read private product submissions"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'mdc-product-submissions'
    and public.is_marketplace_admin()
  );

drop policy if exists "Marketplace admins can view creator profiles for moderation" on public.profiles;
create policy "Marketplace admins can view creator profiles for moderation"
  on public.profiles
  for select
  to authenticated
  using (public.is_marketplace_admin());

