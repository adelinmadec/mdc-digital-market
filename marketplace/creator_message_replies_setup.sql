-- MDC Digital Market — autoriser les réponses privées des créateurs
-- À exécuter dans Supabase SQL Editor après buyer_creator_messaging_setup.sql.

create or replace function public.mdc_can_creator_reply(
  p_product_id uuid,
  p_sender_id uuid,
  p_recipient_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.marketplace_products p
    join public.creator_messages m
      on m.product_id = p.id
    where p.id = p_product_id
      and p.creator_id = p_sender_id
      and m.sender_id = p_recipient_id
      and m.recipient_id = p_sender_id
      and m.product_id = p_product_id
      and p_sender_id <> p_recipient_id
  );
$$;

revoke all on function public.mdc_can_creator_reply(uuid, uuid, uuid) from public;
grant execute on function public.mdc_can_creator_reply(uuid, uuid, uuid) to authenticated;

drop policy if exists "Authenticated buyers can contact product creators" on public.creator_messages;
drop policy if exists "Buyers and creators can reply in product conversations" on public.creator_messages;

create policy "Buyers and creators can reply in product conversations"
  on public.creator_messages
  for insert
  to authenticated
  with check (
    auth.uid() = sender_id
    and sender_id <> recipient_id
    and product_id is not null
    and (
      -- Premier message : un acheteur contacte le créateur propriétaire du produit.
      exists (
        select 1
        from public.marketplace_products p
        where p.id = product_id
          and p.creator_id = recipient_id
          and p.moderation_status = 'approved'
          and p.creator_visible = true
          and p.withdrawn_at is null
      )
      or
      -- Réponse : seul le créateur peut répondre à un acheteur qui l'a déjà contacté.
      public.mdc_can_creator_reply(product_id, sender_id, recipient_id)
    )
  );
