-- MDC Digital Market: contrôle structurel des archives ZIP
-- À exécuter dans Supabase SQL Editor avant d'activer les nouvelles soumissions.
alter table public.marketplace_products
  add column if not exists archive_check_status text not null default 'pending'
    check (archive_check_status in ('pending','checking','valid','rejected','error')),
  add column if not exists archive_check_report jsonb not null default '{}'::jsonb,
  add column if not exists archive_sha256 text,
  add column if not exists archive_checked_at timestamptz,
  add column if not exists security_reviewed_at timestamptz,
  add column if not exists security_reviewed_by uuid references auth.users(id) on delete set null;

create index if not exists marketplace_products_archive_check_idx
  on public.marketplace_products(archive_check_status, moderation_status);

-- Les champs de contrôle ne sont jamais modifiables par les créateurs.
revoke update (archive_check_status, archive_check_report, archive_sha256,
  archive_checked_at, security_reviewed_at, security_reviewed_by)
  on public.marketplace_products from anon, authenticated;
grant update (security_reviewed_at, security_reviewed_by)
  on public.marketplace_products to authenticated;

-- Une nouvelle archive invalide les anciens résultats de contrôle et de revue.
create or replace function public.mdc_reset_archive_review()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.archive_check_status := 'pending';
    new.archive_check_report := '{}'::jsonb;
    new.archive_sha256 := null;
    new.archive_checked_at := null;
    new.security_reviewed_at := null;
    new.security_reviewed_by := null;
  elsif new.zip_path is distinct from old.zip_path then
    new.archive_check_status := 'pending';
    new.archive_check_report := '{}'::jsonb;
    new.archive_sha256 := null;
    new.archive_checked_at := null;
    new.security_reviewed_at := null;
    new.security_reviewed_by := null;
    new.moderation_status := 'pending';
    new.creator_visible := false;
  end if;

  if new.moderation_status = 'approved' then
    if new.archive_check_status <> 'valid' then
      raise exception 'Archive ZIP must pass structural validation before approval';
    end if;
    if new.security_reviewed_at is null or new.security_reviewed_by is null then
      raise exception 'A separate security review is required before approval';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists mdc_reset_archive_review on public.marketplace_products;
create trigger mdc_reset_archive_review
before insert or update of zip_path, moderation_status, archive_check_status,
  security_reviewed_at, security_reviewed_by
on public.marketplace_products
for each row execute function public.mdc_reset_archive_review();

-- Les colonnes de revue manuelle ne peuvent être renseignées que par un administrateur.
create or replace function public.mdc_validate_security_reviewer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.security_reviewed_at is distinct from old.security_reviewed_at
     or new.security_reviewed_by is distinct from old.security_reviewed_by then
    if not exists (
      select 1 from public.marketplace_admins a
      where a.user_id = auth.uid()
    ) then
      raise exception 'Only marketplace admins can record a security review';
    end if;
    if new.security_reviewed_at is not null then
      new.security_reviewed_by := auth.uid();
    else
      new.security_reviewed_by := null;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists mdc_validate_security_reviewer on public.marketplace_products;
create trigger mdc_validate_security_reviewer
before update of security_reviewed_at, security_reviewed_by
on public.marketplace_products
for each row execute function public.mdc_validate_security_reviewer();

revoke all on function public.mdc_reset_archive_review() from public;
revoke all on function public.mdc_validate_security_reviewer() from public;
