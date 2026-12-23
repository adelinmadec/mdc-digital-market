-- MDC Digital Market — configuration Auth initiale
-- À exécuter une seule fois dans Supabase > SQL Editor.
-- Ne configure PAS les paiements, les annonces ou les téléchargements.

do $$ begin
  create type public.seller_status as enum ('pending','approved','suspended');
exception when duplicate_object then null;
end $$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  seller_status public.seller_status not null default 'pending',
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
grant select on public.profiles to authenticated;

drop policy if exists "Creators can read own profile" on public.profiles;
create policy "Creators can read own profile"
  on public.profiles for select to authenticated
  using (auth.uid() = id);

create or replace function public.handle_new_creator()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
             split_part(new.email, '@', 1), 'Créateur MDC')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_mdc on auth.users;
create trigger on_auth_user_created_mdc
  after insert on auth.users
  for each row execute procedure public.handle_new_creator();

-- Aucun droit de modifier seller_status depuis le navigateur.
-- Les validations de créateurs devront être faites côté serveur.
