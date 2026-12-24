-- MDC Digital Market — espace acheteur et historique sécurisé
-- À exécuter une seule fois dans Supabase SQL Editor.
-- Aucun paiement ni téléchargement n'est activé par cette migration.

create table if not exists public.buyer_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 80),
  country text not null default '' check (char_length(country) <= 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.buyer_profiles enable row level security;
grant select, insert, update on public.buyer_profiles to authenticated;

drop policy if exists "Buyers read own profile" on public.buyer_profiles;
create policy "Buyers read own profile"
  on public.buyer_profiles for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Buyers create own profile" on public.buyer_profiles;
create policy "Buyers create own profile"
  on public.buyer_profiles for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Buyers update own profile" on public.buyer_profiles;
create policy "Buyers update own profile"
  on public.buyer_profiles for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create or replace function public.set_buyer_profile_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists buyer_profiles_updated_at on public.buyer_profiles;
create trigger buyer_profiles_updated_at
before update on public.buyer_profiles
for each row execute function public.set_buyer_profile_updated_at();

-- Les commandes ne peuvent être créées/modifiées que par le backend de confiance
-- (webhook de paiement avec clé service_role, jamais depuis le navigateur).
create table if not exists public.marketplace_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  order_number text not null unique,
  status text not null default 'pending'
    check (status in ('pending','paid','cancelled','refunded','disputed')),
  currency text not null default 'USD' check (currency = 'USD'),
  subtotal_usd numeric(10,2) not null check (subtotal_usd >= 0),
  fees_usd numeric(10,2) not null default 0 check (fees_usd >= 0),
  total_usd numeric(10,2) not null check (total_usd >= 0),
  payment_provider text not null default 'pending',
  created_at timestamptz not null default now(),
  paid_at timestamptz
);

create index if not exists marketplace_orders_user_created_idx
  on public.marketplace_orders(user_id, created_at desc);

alter table public.marketplace_orders enable row level security;
grant select on public.marketplace_orders to authenticated;

drop policy if exists "Buyers read own orders" on public.marketplace_orders;
create policy "Buyers read own orders"
  on public.marketplace_orders for select to authenticated
  using (auth.uid() = user_id);

create table if not exists public.marketplace_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.marketplace_orders(id) on delete restrict,
  product_id uuid references public.marketplace_products(id) on delete set null,
  product_title text not null,
  quantity integer not null default 1 check (quantity = 1),
  unit_price_usd numeric(10,2) not null check (unit_price_usd >= 0),
  license_type text not null,
  created_at timestamptz not null default now()
);

create index if not exists marketplace_order_items_order_idx
  on public.marketplace_order_items(order_id);

alter table public.marketplace_order_items enable row level security;
grant select on public.marketplace_order_items to authenticated;

drop policy if exists "Buyers read own order items" on public.marketplace_order_items;
create policy "Buyers read own order items"
  on public.marketplace_order_items for select to authenticated
  using (
    exists (
      select 1 from public.marketplace_orders o
      where o.id = marketplace_order_items.order_id
        and o.user_id = auth.uid()
    )
  );

-- Les droits de téléchargement seront créés uniquement après paiement vérifié.
-- Aucun accès d'écriture client aux commandes ou aux articles.
