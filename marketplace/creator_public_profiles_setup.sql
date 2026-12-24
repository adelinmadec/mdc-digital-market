-- MDC Digital Market — profils publics des créateurs
-- Exécuter dans Supabase SQL Editor. Les champs privés du profil ne sont jamais retournés par cette fonction.

create or replace function public.get_public_creator_profile(p_creator_id uuid)
returns table (
  id uuid,
  display_name text,
  bio text,
  avatar_url text,
  website_url text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.display_name, p.bio, p.avatar_url, p.website_url, p.created_at
  from public.profiles p
  where p.id = p_creator_id
    and exists (
      select 1
      from public.marketplace_products mp
      where mp.creator_id = p.id
        and mp.moderation_status = 'approved'
        and mp.creator_visible = true
        and mp.withdrawn_at is null
    )
  limit 1;
$$;

revoke all on function public.get_public_creator_profile(uuid) from public;
grant execute on function public.get_public_creator_profile(uuid) to anon, authenticated;

comment on function public.get_public_creator_profile(uuid) is
'Returns only public creator identity fields for creators with at least one approved visible product. Never returns private contact fields.';
