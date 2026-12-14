-- =========================================================
-- Senshoot Sénégal — Ferme les écritures directes depuis le navigateur
--
-- Peut être exécuté tout de suite, sans redéployer le site : le code
-- écrit déjà les commandes avec le client admin (service_role).
-- =========================================================
begin;

-- 1. Un compte ne doit jamais pouvoir s'inscrire comme administrateur.
--    Le rôle demandé à l'inscription vient du navigateur : on n'accepte
--    que "client" et "photographer".
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role user_role;
  v_first_name text;
  v_last_name text;
  v_slug text;
begin
  v_role := case new.raw_user_meta_data->>'role'
              when 'photographer' then 'photographer'::user_role
              else 'client'::user_role
            end;
  v_first_name := new.raw_user_meta_data->>'first_name';
  v_last_name := new.raw_user_meta_data->>'last_name';

  insert into public.profiles (id, role, first_name, last_name)
  values (new.id, v_role, v_first_name, v_last_name)
  on conflict (id) do nothing;

  if v_role = 'photographer' then
    v_slug := lower(regexp_replace(
      coalesce(v_first_name, '') || '-' || coalesce(v_last_name, ''),
      '[^a-zA-Z0-9]+', '-', 'g'
    )) || '-' || substr(new.id::text, 1, 6);

    insert into public.photographers (profile_id, slug, status)
    values (new.id, v_slug, 'pending')
    on conflict (profile_id) do nothing;
  end if;

  return new;
end;
$$;

-- 2. Les commandes et leurs articles ne sont créés que par le serveur.
--    Sans cela, un client connecté pouvait créer une commande déjà
--    "payée" et télécharger les originaux sans payer.
drop policy if exists "Un client peut créer sa propre commande" on orders;
drop policy if exists "Un client peut ajouter des articles à sa propre commande" on order_items;

-- 3. Une photo ne peut pointer que vers un fichier de sa propre galerie.
drop policy if exists "Un photographe peut ajouter des photos à ses galeries" on photos;
create policy "Un photographe peut ajouter des photos à ses galeries"
  on photos for insert
  with check (
    gallery_id in (
      select g.id from galleries g
      join events e on e.id = g.event_id
      join photographers p on p.id = e.photographer_id
      where p.profile_id = auth.uid()
    )
    and starts_with(original_url, gallery_id::text || '/')
    and position('..' in original_url) = 0
  );

-- 4. Une transaction de paiement ne sert qu'une fois, qu'il s'agisse
--    d'un achat de photos ou d'un abonnement.
create or replace function public.prevent_transaction_reuse()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_used boolean;
begin
  if new.provider_transaction_id is null then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtext(new.provider_transaction_id));

  if tg_table_name = 'payments' then
    select exists (select 1 from subscription_payments where provider_transaction_id = new.provider_transaction_id) into v_used;
  else
    select exists (select 1 from payments where provider_transaction_id = new.provider_transaction_id) into v_used;
  end if;

  if v_used then
    raise exception 'transaction déjà utilisée' using errcode = 'unique_violation';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_payments_transaction_reuse on payments;
create trigger trg_payments_transaction_reuse
  before insert or update of provider_transaction_id on payments
  for each row execute function public.prevent_transaction_reuse();

drop trigger if exists trg_subscription_payments_transaction_reuse on subscription_payments;
create trigger trg_subscription_payments_transaction_reuse
  before insert or update of provider_transaction_id on subscription_payments
  for each row execute function public.prevent_transaction_reuse();

commit;
