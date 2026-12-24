-- MDC Digital Market — retrait définitif des annonces par leur créateur
-- À exécuter après catalogue_creator_setup.sql et product_editing_setup.sql.
alter table public.marketplace_products
  add column if not exists withdrawn_at timestamptz;

grant update (withdrawn_at) on public.marketplace_products to authenticated;

create or replace function public.prevent_product_relisting_after_withdrawal()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.withdrawn_at is not null then
    raise exception 'Cette annonce a été retirée définitivement et ne peut pas être réactivée.';
  end if;
  if new.withdrawn_at is not null then
    new.creator_visible := false;
  end if;
  return new;
end;
$$;

drop trigger if exists marketplace_product_withdrawal_guard on public.marketplace_products;
create trigger marketplace_product_withdrawal_guard
before update on public.marketplace_products
for each row execute function public.prevent_product_relisting_after_withdrawal();

drop policy if exists "Creators can edit own submissions" on public.marketplace_products;
create policy "Creators can edit own submissions"
on public.marketplace_products
for update to authenticated
using (auth.uid() = creator_id and withdrawn_at is null)
with check (auth.uid() = creator_id);
