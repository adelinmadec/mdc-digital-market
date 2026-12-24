-- MDC Digital Market — profils créateurs et messagerie privée
-- À exécuter une seule fois dans Supabase > SQL Editor après auth_setup.sql.

alter table public.profiles
  add column if not exists bio text not null default '',
  add column if not exists avatar_url text not null default '',
  add column if not exists website_url text not null default '';

alter table public.profiles
  drop constraint if exists profiles_bio_length,
  add constraint profiles_bio_length check (char_length(bio) <= 600),
  drop constraint if exists profiles_avatar_url_length,
  add constraint profiles_avatar_url_length check (char_length(avatar_url) <= 500),
  drop constraint if exists profiles_website_url_length,
  add constraint profiles_website_url_length check (char_length(website_url) <= 500);

grant update (display_name, bio, avatar_url, website_url) on public.profiles to authenticated;
drop policy if exists "Creators can update own public profile" on public.profiles;
create policy "Creators can update own public profile"
  on public.profiles for update to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

create table if not exists public.creator_messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 3000),
  created_at timestamptz not null default now(),
  constraint creator_messages_no_self_message check (sender_id <> recipient_id)
);
create index if not exists creator_messages_sender_created_idx
  on public.creator_messages(sender_id, created_at desc);
create index if not exists creator_messages_recipient_created_idx
  on public.creator_messages(recipient_id, created_at desc);

alter table public.creator_messages enable row level security;
grant select, insert on public.creator_messages to authenticated;

drop policy if exists "Participants can read their messages" on public.creator_messages;
create policy "Participants can read their messages"
  on public.creator_messages for select to authenticated
  using (auth.uid() = sender_id or auth.uid() = recipient_id);

drop policy if exists "Users can send messages as themselves" on public.creator_messages;
create policy "Users can send messages as themselves"
  on public.creator_messages for insert to authenticated
  with check (auth.uid() = sender_id and sender_id <> recipient_id);
