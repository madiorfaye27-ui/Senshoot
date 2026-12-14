-- =========================================================
-- Senshoot Sénégal — Demandes de retrait créées par le serveur seulement
--
-- À EXÉCUTER APRÈS le déploiement du code correspondant : avant, la
-- route des retraits écrit encore avec les droits du photographe.
-- =========================================================
begin;

-- Sans cela, un photographe pouvait créer une demande du montant de son
-- choix sans passer par le calcul du solde.
drop policy if exists "Un photographe crée ses propres demandes de retrait" on payouts;

-- Une seule demande en attente à la fois : empêche d'envoyer plusieurs
-- demandes simultanées pour retirer deux fois le même solde.
create unique index if not exists payouts_one_pending_per_photographer
  on payouts (photographer_id)
  where status = 'pending';

commit;
