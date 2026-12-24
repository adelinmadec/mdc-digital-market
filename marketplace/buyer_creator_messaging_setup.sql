-- MDC Digital Market — autoriser les acheteurs connectés à contacter les créateurs
-- À exécuter une seule fois dans Supabase SQL Editor après les migrations profils et catalogue.

-- Les acheteurs sont authentifiés par Supabase Auth, mais ne possèdent pas forcément
-- de ligne dans public.profiles. Les deux identifiants doivent donc référencer auth.users.
alter table public.creator_messages
  drop constraint if exists creator_messages_sender_id_fkey,
  drop constraint if exists creator_messages_recipient_id_fkey;

alter table public.creator_messages
  add constraint creator_messages_sender_id_fkey
    foreign key (sender_id) references auth.users(id) on delete cascade,
  add constraint creator_messages_recipient_id_fkey
    foreign key (recipient_id) references auth.users(id) on delete cascade;

alter table public.creator_messages
  add column if not exists product_id uuid references public.marketplace_products(id) on delete set null;

create index if not exists creator_messages_product_created_idx
  on public.creator_messages(product_id, created_at desc);

-- Seul le créateur propriétaire d'une annonce peut recevoir un message associé à celle-ci.
drop policy if exists "Users can send messages as themselves" on public.creator_messages;
drop policy if exists "Authenticated buyers can contact product creators" on public.creator_messages;
create policy "Authenticated buyers can contact product creators"
  on public.creator_messages for insert to authenticated
  with check (
    auth.uid() = sender_id
    and sender_id <> recipient_id
    and product_id is not null
    and exists (
      select 1 from public.marketplace_products product
      where product.id = product_id
        and product.creator_id = recipient_id
        and product.moderation_status = 'approved'
        and product.creator_visible = true
    )
  );

-- Lecture réservée à l'expéditeur et au destinataire (politique existante conservée).
