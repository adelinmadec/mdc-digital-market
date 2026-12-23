-- MDC Marketplace PostgreSQL schema foundation.
-- Apply only to a new, secured backend database after review.
-- Monetary amounts are integer minor units (e.g. cents), never floats.

create extension if not exists pgcrypto;

create type public.seller_status as enum ('pending','approved','suspended');
create type public.listing_status as enum ('draft','pending_review','rejected','active','reserved','sold','withdrawn','paused');
create type public.license_type as enum ('original_exclusive','transferable_resale','personal_non_resale');
create type public.order_status as enum ('pending','paid','failed','refunded','disputed');
create type public.download_status as enum ('active','expired','revoked');
create type public.payout_status as enum ('requested','under_review','approved','processing','paid','rejected','cancelled');
create type public.ledger_kind as enum ('sale_credit','marketplace_commission','refund_debit','payout_debit','payout_reversal','adjustment');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  seller_status public.seller_status not null default 'pending',
  created_at timestamptz not null default now()
);

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id),
  title text not null check (char_length(title) between 4 and 120),
  description text not null check (char_length(description) between 30 and 8000),
  price_minor bigint not null check (price_minor > 0),
  currency char(3) not null,
  license public.license_type not null,
  status public.listing_status not null default 'draft',
  archive_object_key text not null,
  archive_sha256 char(64) not null,
  preview_object_keys jsonb not null default '[]'::jsonb,
  declared_original boolean not null default false,
  third_party_assets jsonb not null default '[]'::jsonb,
  moderation_notes text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index listings_status_created_idx on public.listings(status, created_at desc);
create index listings_archive_sha_idx on public.listings(archive_sha256);

create table public.ownership (
  listing_id uuid primary key references public.listings(id),
  owner_id uuid not null references public.profiles(id),
  license public.license_type not null,
  acquired_at timestamptz not null default now(),
  source_order_id uuid,
  updated_at timestamptz not null default now()
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  amount_minor bigint not null check (amount_minor > 0),
  commission_minor bigint not null check (commission_minor >= 0),
  seller_net_minor bigint not null check (seller_net_minor >= 0),
  currency char(3) not null,
  status public.order_status not null default 'pending',
  provider text not null,
  provider_payment_id text,
  idempotency_key text not null unique,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  check (commission_minor + seller_net_minor = amount_minor)
);
create index orders_buyer_created_idx on public.orders(buyer_id, created_at desc);
create index orders_seller_created_idx on public.orders(seller_id, created_at desc);

alter table public.ownership
  add constraint ownership_source_order_fk foreign key (source_order_id) references public.orders(id);

create table public.download_entitlements (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  buyer_id uuid not null references public.profiles(id),
  listing_id uuid not null references public.listings(id),
  status public.download_status not null default 'active',
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  unique(order_id)
);
create index download_expiry_idx on public.download_entitlements(status, expires_at);

create table public.payout_requests (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id),
  amount_minor bigint not null check (amount_minor > 0),
  currency char(3) not null,
  method text not null check (method in ('faucetpay','external_crypto')),
  destination_encrypted text not null,
  status public.payout_status not null default 'requested',
  provider_reference text,
  transaction_hash text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  paid_at timestamptz
);

create table public.wallet_ledger (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id),
  order_id uuid references public.orders(id),
  payout_id uuid references public.payout_requests(id),
  kind public.ledger_kind not null,
  amount_minor bigint not null check (amount_minor <> 0),
  currency char(3) not null,
  description text not null,
  created_at timestamptz not null default now()
);
create index wallet_seller_created_idx on public.wallet_ledger(seller_id, created_at desc);

create table public.moderation_reports (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  reporter_id uuid references public.profiles(id),
  reason text not null,
  evidence_object_keys jsonb not null default '[]'::jsonb,
  status text not null default 'open' check (status in ('open','investigating','resolved','dismissed')),
  decision text,
  handled_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

-- Enable RLS on every table. Deny anonymous writes. Buyers may read only their
-- own orders/entitlements; sellers may read only their own ledger/payouts;
-- public users may read only approved active listing metadata.
-- Ownership changes, payment confirmation, ledger writes, signed download URL
-- issuance and payout transitions must occur in trusted server transactions.
alter table public.profiles enable row level security;
alter table public.listings enable row level security;
alter table public.ownership enable row level security;
alter table public.orders enable row level security;
alter table public.download_entitlements enable row level security;
alter table public.wallet_ledger enable row level security;
alter table public.payout_requests enable row level security;
alter table public.moderation_reports enable row level security;

-- No permissive policies are intentionally created. Add narrowly scoped,
-- reviewed policies and server-side RPCs before exposing the database.
