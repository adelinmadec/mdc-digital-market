-- MDC Digital Market — catalogue créateur privé et soumissions modérées
-- À exécuter une seule fois dans Supabase SQL Editor.
-- Les produits restent invisibles au public tant qu'un administrateur ne les approuve pas.
create table if not exists public.marketplace_products (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete restrict,
  title text not null check (char_length(trim(title)) between 3 and 90),
  category text not null check (char_length(trim(category)) between 2 and 60),
  subtitle text not null default '' check (char_length(subtitle) <= 150),
  price_usd numeric(10,2) not null check (price_usd >= 0 and price_usd <= 100000),
  description text not null check (char_length(trim(description)) between 10 and 3000),
  features text not null default '' check (char_length(features) <= 2000),
  demo_url text not null default '' check (char_length(demo_url) <= 500),
  icon_path text not null default '',
  preview_paths jsonb not null default '[]'::jsonb check (jsonb_typeof(preview_paths) = 'array'),
  zip_path text not null,
  assets_inventory text not null default '' check (char_length(assets_inventory) <= 2000),
  license_type text not null check (license_type in ('personal','commercial','transferable_resale','exclusive')),
  third_party_resources text not null default '' check (char_length(third_party_resources) <= 2000),
  moderation_status text not null default 'pending' check (moderation_status in ('pending','approved','rejected','changes_requested')),
  creator_visible boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists marketplace_products_creator_idx on public.marketplace_products(creator_id, created_at desc);
create index if not exists marketplace_products_public_idx on public.marketplace_products(moderation_status, creator_visible, created_at desc);
alter table public.marketplace_products enable row level security;
grant select on public.marketplace_products to authenticated, anon;
grant insert (id,creator_id,title,category,subtitle,price_usd,description,features,demo_url,icon_path,preview_paths,zip_path,assets_inventory,license_type,third_party_resources) on public.marketplace_products to authenticated;
grant update (title,category,subtitle,price_usd,description,features,demo_url,icon_path,preview_paths,zip_path,assets_inventory,license_type,third_party_resources,creator_visible) on public.marketplace_products to authenticated;
drop policy if exists "Public can view approved visible products" on public.marketplace_products;
create policy "Public can view approved visible products" on public.marketplace_products for select to anon, authenticated
using (moderation_status = 'approved' and creator_visible = true);
drop policy if exists "Creators can view own submissions" on public.marketplace_products;
create policy "Creators can view own submissions" on public.marketplace_products for select to authenticated
using (auth.uid() = creator_id);
drop policy if exists "Creators can submit products" on public.marketplace_products;
create policy "Creators can submit products" on public.marketplace_products for insert to authenticated
with check (auth.uid() = creator_id and moderation_status = 'pending' and creator_visible = true);
drop policy if exists "Creators can edit own submissions" on public.marketplace_products;
create policy "Creators can edit own submissions" on public.marketplace_products for update to authenticated
using (auth.uid() = creator_id and moderation_status in ('pending','changes_requested'))
with check (auth.uid() = creator_id and moderation_status in ('pending','changes_requested'));

-- Bucket privé : aucun ZIP ou aperçu de soumission n'est publiquement accessible.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('mdc-product-submissions','mdc-product-submissions',false,104857600,
  array['application/zip','application/x-zip-compressed','image/png','image/jpeg','image/webp','image/svg+xml'])
on conflict (id) do update set public=false, file_size_limit=104857600,
  allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Creators upload into their own submission folder" on storage.objects;
create policy "Creators upload into their own submission folder" on storage.objects
for insert to authenticated with check (
  bucket_id='mdc-product-submissions' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "Creators read their own submission files" on storage.objects;
create policy "Creators read their own submission files" on storage.objects
for select to authenticated using (
  bucket_id='mdc-product-submissions' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "Creators update their own submission files" on storage.objects;
create policy "Creators update their own submission files" on storage.objects
for update to authenticated using (
  bucket_id='mdc-product-submissions' and (storage.foldername(name))[1]=auth.uid()::text
) with check (
  bucket_id='mdc-product-submissions' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "Creators delete their own submission files" on storage.objects;
create policy "Creators delete their own submission files" on storage.objects
for delete to authenticated using (
  bucket_id='mdc-product-submissions' and (storage.foldername(name))[1]=auth.uid()::text
);
