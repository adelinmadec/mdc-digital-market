-- MDC Digital Market — administration et modération des produits
-- À exécuter une seule fois dans Supabase > SQL Editor.
-- IMPORTANT : l'ajout d'un administrateur se fait manuellement par le propriétaire du projet.

create table if not exists public.marketplace_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.marketplace_admins enable row level security;
revoke all on public.marketplace_admins from anon, authenticated;
grant select on public.marketplace_admins to authenticated;
drop policy if exists "Admins can view their own admin membership" on public.marketplace_admins;
create policy "Admins can view their own admin membership"
  on public.marketplace_admins for select to authenticated
  using (auth.uid() = user_id);

create or replace function public.is_marketplace_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.marketplace_admins
    where user_id = auth.uid()
  );
$$;
revoke all on function public.is_marketplace_admin() from public;
grant execute on function public.is_marketplace_admin() to authenticated;

alter table public.marketplace_products
  add column if not exists moderation_note text not null default '',
  add column if not exists moderation_reviewed_at timestamptz,
  add column if not exists moderation_reviewed_by uuid references auth.users(id) on delete set null;

grant update (moderation_status, moderation_note, moderation_reviewed_at,
  moderation_reviewed_by, creator_visible) on public.marketplace_products to authenticated;

drop policy if exists "Marketplace admins can review all products" on public.marketplace_products;
create policy "Marketplace admins can review all products"
  on public.marketplace_products for select to authenticated
  using (public.is_marketplace_admin());

drop policy if exists "Marketplace admins can moderate products" on public.marketplace_products;
create policy "Marketplace admins can moderate products"
  on public.marketplace_products for update to authenticated
  using (public.is_marketplace_admin())
  with check (public.is_marketplace_admin());

-- Après avoir identifié votre UUID dans Supabase > Authentication > Users,
-- ajoutez le compte propriétaire avec cette requête en remplaçant l'UUID :
-- insert into public.marketplace_admins (user_id)
-- values ('VOTRE-UUID-AUTH-USER')
-- on conflict (user_id) do nothing;
