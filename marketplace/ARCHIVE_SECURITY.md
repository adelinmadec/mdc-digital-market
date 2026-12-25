# Mise en service du contrôle ZIP

## Ce que le contrôle fait
- Vérifie que l'archive est un ZIP lisible avec un répertoire central cohérent.
- Refuse les archives multi-volumes, chiffrées, ZIP64 (pas encore pris en charge), les chemins absolus ou avec traversée `..`, les liens symboliques, les entrées dupliquées, les méthodes non prises en charge et les ratios de compression suspects.
- Limite l'archive à 100 Mio, 5 000 entrées et 500 Mio de taille décompressée déclarée.
- Calcule un SHA-256 pour identifier exactement le fichier soumis.
- Signale les extensions exécutables ou serveur, sans conclure automatiquement qu'elles sont malveillantes.

**Limite importante : ce n'est pas un antivirus.** La fonction inspecte les métadonnées du ZIP et ne décompresse pas les fichiers, ne détecte pas les virus et ne prouve pas que le contenu est sûr. L'administrateur doit télécharger le ZIP, l'analyser avec un antivirus à jour et vérifier les fichiers, les licences et les droits avant de cocher la revue de sécurité et d'approuver.

## Installation
1. Dans Supabase > SQL Editor, exécuter `marketplace/archive_security_setup.sql`.
2. Installer Supabase CLI sur un ordinateur, ouvrir un terminal dans une copie du dépôt, puis se connecter :
   ```sh
   supabase login
   supabase link --project-ref hmjwtqycfywogufvasde
   supabase functions deploy scan-submission
   ```
3. Vérifier dans Supabase > Edge Functions que `scan-submission` est déployée.
4. Ne jamais mettre la clé `service_role` dans le dépôt ni dans le navigateur. La fonction utilise les secrets serveur Supabase.
5. Attendre le déploiement GitHub Pages de la mise à jour du formulaire et de l'administration.

## Flux
- Le créateur envoie le ZIP dans le bucket privé et crée la fiche.
- Le navigateur appelle la fonction Edge avec la session Supabase; la fonction vérifie l'identité et le chemin appartenant au créateur, puis inspecte l'archive.
- Un ZIP refusé ou un contrôle indisponible reste bloqué.
- Pour approuver, l'administrateur doit avoir un contrôle structurel valide, télécharger le ZIP, faire une analyse antivirus indépendante et cocher la confirmation de revue.
- Remplacer le ZIP remet automatiquement les contrôles et la revue de sécurité à zéro.

Les paiements et téléchargements acheteurs restent désactivés tant que les contrôles de sécurité complets et les tests de production ne sont pas terminés.
