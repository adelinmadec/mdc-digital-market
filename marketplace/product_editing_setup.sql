-- MDC Digital Market — édition des annonces et nouvelle modération
-- À exécuter après catalogue_creator_setup.sql.
create or replace function public.mark_product_for_review()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if row(new.title,new.category,new.subtitle,new.price_usd,new.description,new.features,
         new.demo_url,new.icon_path,new.preview_paths,new.zip_path,new.assets_inventory,
         new.license_type,new.third_party_resources)
     is distinct from
     row(old.title,old.category,old.subtitle,old.price_usd,old.description,old.features,
         old.demo_url,old.icon_path,old.preview_paths,old.zip_path,old.assets_inventory,
         old.license_type,old.third_party_resources) then
    new.moderation_status := 'pending';
  end if;
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists marketplace_product_review_on_edit on public.marketplace_products;
create trigger marketplace_product_review_on_edit
before update on public.marketplace_products
for each row execute function public.mark_product_for_review();

drop policy if exists "Creators can edit own submissions" on public.marketplace_products;
create policy "Creators can edit own submissions" on public.marketplace_products
for update to authenticated
using (auth.uid() = creator_id)
with check (auth.uid() = creator_id);
