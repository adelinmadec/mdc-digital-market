# MDC Digital Market — préparation du backend

Ce guide prépare la mise en service. Il ne signifie pas que les paiements, les comptes ou les téléchargements sont déjà actifs.

## 1. État actuel

Le site public est hébergé sur GitHub Pages. Les formulaires créateur sont des prototypes front-end : ils ne créent pas de compte, ne téléversent pas de ZIP et ne publient rien. Aucun paiement réel ne doit être proposé avant l'installation du backend et la validation complète des flux.

Le dernier déploiement GitHub Pages du commit d'inscription créateur est terminé avec succès. Le site reste néanmoins une vitrine statique.

## 2. Architecture cible

- **Interface publique** : GitHub Pages, catalogue des seules annonces approuvées et actives.
- **Authentification créateur** : Supabase Auth avec vérification d'adresse e-mail et contrôle du statut vendeur.
- **Base de données** : PostgreSQL/Supabase. Le schéma `schema.sql` est une base de conception, pas une migration prête à appliquer sans revue.
- **Stockage privé** : bucket privé pour les ZIP, captures et preuves de modération. Aucun lien public permanent vers une archive payante.
- **API serveur** : fonctions serveur/Edge Functions pour les commandes, webhooks, droits de téléchargement, transferts et retraits.
- **Paiement** : FaucetPay Merchant uniquement après confirmation des fonctions réellement disponibles sur le compte MDC. Un webhook signé doit être vérifié côté serveur.
- **Administration** : validation des créateurs, contrôle des fichiers, modération et traitement des litiges.

## 3. Préparer le projet Supabase

1. Créer un projet Supabase dédié à MDC Digital Market.
2. Choisir une région adaptée aux utilisateurs et aux exigences de protection des données.
3. Activer la vérification des e-mails dans Auth.
4. Ne pas rendre les tables privées accessibles avec des règles permissives.
5. Créer des environnements séparés pour les tests et la production si possible.
6. Conserver les secrets uniquement dans les variables d'environnement des fonctions serveur.

Pour préparer l'intégration au site, les seules valeurs de configuration publique qui pourront être demandées sont :
- l'URL du projet Supabase ;
- la clé publique `anon` ou `publishable`.

**Ne jamais transmettre** la clé `service_role`, un secret de fonction, un mot de passe, une clé API FaucetPay, un PIN ou une phrase de récupération dans le chat ou dans le code public GitHub.

## 4. Point technique à résoudre avant la migration SQL

Le parcours acheteur demandé est un achat invité : le client ne doit pas être obligé de créer un compte avant de payer. Or le schéma SQL initial relie actuellement l'acheteur à `profiles`, et `profiles.id` dépend de `auth.users`. Il faut donc concevoir explicitement un registre d'acheteurs invités avant d'appliquer le schéma.

La version de production devra :
- créer une commande en attente avec un identifiant aléatoire et une clé d'idempotence ;
- vérifier le paiement auprès du fournisseur et par webhook signé ;
- créer ou retrouver un profil acheteur invité côté serveur après confirmation ;
- enregistrer l'achat et le droit d'accès au téléchargement dans une transaction ;
- émettre un lien privé à durée limitée, révocable et à usage contrôlé ;
- permettre une récupération par reçu et défi de vérification, sans se fier uniquement au téléphone, à l'adresse IP ou à l'empreinte du navigateur.

Les identifiants d'achat et les droits de propriété doivent être conservés côté serveur. Le cookie sécurisé n'est qu'un confort pour reconnaître un navigateur.

## 5. Règles de sécurité non négociables

- Le navigateur ne décide jamais qu'un paiement est réussi.
- Le navigateur ne peut jamais s'attribuer un solde, un droit de téléchargement ou la propriété d'un modèle.
- Les webhooks doivent vérifier la signature, le montant, la devise, la référence et l'état du paiement ; ils doivent être idempotents.
- Le transfert d'une licence exclusive ou revendable doit être atomique et contrôlé par le serveur.
- Les archives sont stockées dans un bucket privé et contrôlées contre les fichiers malveillants et les chemins ZIP dangereux.
- Les retraits sont initiés depuis un solde comptable calculé à partir d'un ledger immuable ; les premières demandes doivent être validées manuellement.
- La clé Supabase `service_role` ne doit jamais apparaître dans HTML, JavaScript public ou dépôt GitHub.
- Aucune adresse de portefeuille ni donnée de paiement ne doit être collectée par une page statique non sécurisée.

## 6. Conditions avant ouverture des ventes

Les ventes restent désactivées jusqu'à ce que les points suivants soient testés de bout en bout :
- inscription, connexion, vérification e-mail et suspension d'un créateur ;
- téléversement privé, contrôle antivirus et modération ;
- paiement réel de test et vérification du webhook ;
- achat invité et création automatique du profil acheteur ;
- téléchargement privé pendant sept jours puis expiration ;
- achat exclusif avec retrait automatique de la vitrine ;
- revente autorisée uniquement pour une licence explicitement transférable ;
- calcul de commission, remboursements, litiges et écritures de ledger ;
- demande de retrait et rapprochement de la transaction ;
- tests d'accès non autorisé, de rejeu de webhook et de doubles achats concurrents.

## 7. Informations nécessaires pour passer à l'intégration

Quand le projet Supabase sera créé, fournir uniquement son URL et sa clé publique `anon`/`publishable`. Nous pourrons alors préparer la configuration publique et les fonctions serveur sans exposer de secrets. Les paramètres FaucetPay seront configurés uniquement dans les secrets du backend, jamais dans le dépôt public.
