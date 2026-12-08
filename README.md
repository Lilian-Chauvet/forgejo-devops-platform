# Infrastructure Forgejo — LogisticoTrain

Cette infrastructure héberge le dépôt, le pipeline CI/CD et l'application déployée :

| Service | Rôle | Accès |
|---|---|---|
| `forgejo` | serveur Git + Forgejo Actions + registre d'images | http://localhost:3000 |
| `runner` | runner Forgejo qui exécute les jobs | — |
| `docker-in-docker` | démon Docker des jobs **et** de la production LogisticoTrain | application : http://localhost:8088 |

## Ce qui est stocké où

| Volume / dossier | Contenu | Sauvegarde |
|---|---|---|
| volume `forgejo_fg_data` | dépôts, comptes, secrets du pipeline, **registre d'images** (images de CI et de l'application) | `backup/data.tar.gz` |
| volume `forgejo_docker_data` | tout le démon du dind : conteneurs et volumes de la production | données de la prod uniquement : `backup/prod/*.tar.gz` |
| dossier `data/` | configuration et enregistrement du runner | dossier local, livré avec le projet |

## Installer / récupérer le projet

1. Récupérer l'archive `Forgejo.zip` (R5.09 - Projet Virtualisation CI/CD > Livrables > Forgejo > Forgejo.zip) et la dézipper.
2. Depuis ce dossier, restaurer Forgejo :
   ```powershell
   docker compose down
   docker compose --profile restore run --rm forgejo-restore
   docker compose up -d
   ```
   La commande `restore` remet le contenu de `backup/data.tar.gz` dans le volume de Forgejo.
3. Ouvrir http://localhost:3000, récupérer l'URL du dépôt LogisticoTrain et le cloner.
4. Remettre la production en route : voir « Relancer la production » ci-dessous.

## Le pipeline

Le pipeline est défini dans le dépôt LogisticoTrain, dans `.forgejo/workflows/forgejo-ci.yaml` (détail des jobs dans le README du dépôt).
Seul un tag de release `vX.Y.Z` (posé sur un commit de `master`) publie les images et les déploie dans le dind : l'application est servie sur http://localhost:8088. Un push sur `master` ne fait que les tests.

Les images de CI (`ci-java`, `ci-python`, `ci-docker`) sont construites par `ci\build-images.bat`.

### Cache des dépendances (`actions/cache`)

Les jobs mettent en cache leurs dépendances (npm, pip, Maven, MongoDB embarqué) dans le serveur de cache du runner. Deux réglages le font marcher, à garder en réinstallant :

- `data/runner-config.yml` : `cache.enabled: true`, `cache.host: forgejo-runner.local`, `cache.port: 33319` (port fixe).
- `docker-compose.yaml` : l'alias `forgejo-runner.local` du conteneur `forgejo-runner` sur le réseau `dindnet`.

Le nom **doit contenir un point**. Les jobs tournent dans le dind, dont le DNS ne transmet pas les noms sans point au résolveur parent : avec `forgejo-runner`, le cache n'est jamais restauré (`getaddrinfo ENOTFOUND forgejo-runner` dans le log de l'étape de cache) et `npm ci` passe de ~10 s à 3 à 10 min.

Après un changement de ces fichiers, recréer le runner : `docker compose up -d --force-recreate runner`. Pour vérifier, lancer deux fois le pipeline : au 2e run, l'étape « Cache NPM » du job front affiche `Cache restored`.

## Sauvegarder

Forgejo démarré, depuis ce dossier :

```powershell
docker compose --profile backup run --rm forgejo-backup
.\backup-prod.bat
```

- La première commande archive Forgejo dans `backup/data.tar.gz` (dépôts, secrets, registre d'images).
- `backup-prod.bat` archive les données de la production dans `backup/prod/` : `mariadb_data`, `mongo_data` et `redis_data`. Les bases sont arrêtées quelques secondes pendant la copie, pour une sauvegarde cohérente, puis redémarrées.

> Juste après `backup-prod.bat`, la première requête de l'API REST peut échouer une fois (l'API garde des connexions vers l'ancienne instance de MariaDB) ; les suivantes fonctionnent.

## Charger le jeu de données de démo

La démo montre que les données de la version N sont conservées par le déploiement de la version N+1 : il faut donc des données en prod. Les rames ne se créent que par le flux WebSocket du conducteur, le jeu de démo est donc inséré directement dans les bases.

Forgejo démarré et la prod déployée (schéma créé par `wsapi`), depuis ce dossier :

```powershell
.\seed-prod.bat
```

- Fichiers lus dans le dépôt voisin `..\Logisticotrain\deploy\demo\` : `demo-data.sql` (MariaDB) et `demo-history.js` (MongoDB), passés aux conteneurs de la prod par l'entrée standard.
- Contenu : 6 voies (1 et 2 occupées, 3 interdite, 4 à 6 libres), 3 rames (2 sur une voie avec 3 tâches chacune, 1 en attente d'une voie) et leur historique d'actions.
- Le SQL n'utilise que les colonnes de V1 : il se charge sur la v1.1.x (avant la fonctionnalité) comme sur la v1.2.0.
- Idempotent : relancé, il ne crée pas de doublon (`INSERT IGNORE`) ; la collection `actions` est vidée puis remplie.
- Variable facultative `PROJECT` (défaut `logisticotrain-prod`), comme pour `backup-prod.bat`.

Préparation de la démo : `seed-prod.bat`, puis `backup-prod.bat` pour sauvegarder cet état « N » (retour avec `restore-prod.bat` pour répéter la démo).

## Relancer la production

### Même machine (redémarrage du PC, `docker compose down` puis `up -d` **sans `-v`**)

Rien à faire : le volume `forgejo_docker_data` est conservé et les conteneurs de la production sont en `restart: always`. Le dind les relance au démarrage, avec leurs données. Vérifier au bout d'une à deux minutes :

```powershell
docker exec forgejo-docker-in-docker-1 docker ps
```

### Nouvelle machine, ou après `docker compose down -v`

Le dind repart vide, mais les images de l'application sont dans le registre (restauré avec Forgejo).

1. Restaurer Forgejo (voir « Installer / récupérer le projet »).
2. **Avant le déploiement**, restaurer les données de la production (si `backup/prod/` existe) :
   ```powershell
   .\restore-prod.bat
   ```
   Les volumes sont créés avec les labels de docker compose : le déploiement les reprend, et les bases ne sont pas réinitialisées.
3. Redéployer la dernière release : dans Forgejo, dépôt LogisticoTrain > **Actions**, ouvrir le pipeline du dernier tag `vX.Y.Z` et le relancer.
   À défaut, depuis le clone du dépôt, supprimer puis repousser le tag (ex. `v1.0.0`) :
   ```powershell
   git push origin :refs/tags/v1.0.0
   git push origin v1.0.0
   ```
   Le pipeline du tag reconstruit, publie et déploie cette version, puis lance le smoke test.
4. L'application est disponible sur http://localhost:8088.

Sans l'étape 2, l'application est déployée avec des bases vides (initialisées par les scripts du dépôt).

`restore-prod.bat` fonctionne aussi sur une production déjà en route : il arrête les bases, **remplace** leurs données par la sauvegarde, puis les redémarre.
