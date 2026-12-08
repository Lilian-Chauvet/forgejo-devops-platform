# Déroulé de la démo : quoi faire, quoi dire

> Les autres fiches : [1 - Avant la démo](1-AVANT-LA-DEMO.md) · [2 - Le pipeline](2-PIPELINE.md)

> **Où voir la version ?** Sur **toutes les pages** de l'application, en **bas à droite**, en petit texte gris :
> `My Train Auto History — front v1.1.1 · API v1.1.1`
> - `front` : la version de l'image du front (inscrite au build) ;
> - `API` : la version renvoyée par l'API REST. On peut aussi l'ouvrir directement : http://localhost:8088/api/v1/version (`{"name":"rest-api","version":"v1.1.1"}`).
>
> Pensez à **zoomer le navigateur** (Ctrl +) pendant la démo, sinon le jury ne pourra pas le lire.

**Ce que le sujet demande de montrer :**
- l'application déployée en **version N** ;
- une nouvelle version poussée, qui **déclenche automatiquement le pipeline** ;
- la **version N+1** déployée, avec une nouvelle fonctionnalité et un changement du modèle de données ;
- les **retours et rapports** produits par le pipeline.

**Notre version N** : `v1.1.1`, avec des données. **Notre version N+1** : `v1.2.0`, avec le **motif d'interdiction d'une voie** et la migration **V2** de la base.

```mermaid
timeline
    title Déroulé (≈ 15 min + durée du pipeline)
    Version N : application v1.1.1 avec ses données
    Le changement : PR et sa CI verte, migration V2
    Mise en production : git push du tag v1.2.0
    Pendant le pipeline : tests, rapports, construction des images
    Version N+1 : v1.2.0, mêmes données, nouvelle fonctionnalité
```

---

## Préparation (avant de passer)

**À vérifier :**
- [ ] Forgejo démarré, **aucun pipeline en cours**.
- [ ] La prod répond sur http://localhost:8088, avec `front v1.1.1 · API v1.1.1` en bas à droite de la page.
- [ ] `master` contient la fonctionnalité, le tag `v1.2.0` **n'existe pas** :
  ```powershell
  git ls-remote --tags origin v1.2.0
  ```
  Cette commande ne doit rien afficher.

**Onglets à ouvrir dans le navigateur :**
1. http://localhost:8088, connecté en **opérateur** ;
2. http://localhost:8088, connecté en **technicien** ;
3. Forgejo › dépôt › **Actions** ;
4. Forgejo › la **PR** `feature/motif-interdiction` → `develop` (fusionnée), onglet des fichiers modifiés ;
5. http://localhost:8088/api/v1/version (version de l'API en JSON).

**À ouvrir dans l'éditeur :**
- un terminal **PowerShell**, placé dans le dépôt, sur la branche `master` à jour :
  ```powershell
  git checkout master
  ```
  ```powershell
  git pull
  ```
- `RealtimeAPI/src/main/resources/db/migration/V2__voie_motif_interdiction.sql`.

---

## Étape 1 : la version N (≈ 2 min)

**Faire**
- Onglet opérateur : montrer la version, **en bas à droite de la page** (`My Train Auto History — front v1.1.1 · API v1.1.1`), puis l'onglet `/api/v1/version`. Montrer ensuite les voies (1 et 2 occupées, 3 interdite, 4 à 6 libres) et les rames.
- Cliquer sur une rame occupée (« Details ») : ses tâches et son historique.
- Dans la liste des voies, montrer qu'on peut interdire une voie, mais **sans pouvoir dire pourquoi**.

**Dire**
> « Voici l'application en production, en version 1.1.1. Elle contient des données : des voies, des rames en maintenance, leurs tâches et l'historique des actions. Aujourd'hui, un opérateur peut interdire une voie, mais il ne peut pas en indiquer la raison. C'est ce qu'apporte la version suivante. »

> « L'application a plusieurs couches : un front React, deux API (Flask en Python et Spring en Java), MariaDB, MongoDB, RabbitMQ pour le temps réel, et Redis pour les sessions. Tout tourne dans des conteneurs Docker. »

## Étape 2 : le changement (≈ 2 min)

**Faire**
- Onglet de la PR : montrer les fichiers modifiés (front, API Flask, entité Java, migration) et le **pipeline vert de la PR**.
- Ouvrir `V2__voie_motif_interdiction.sql`.

**Dire**
> « Le développeur a travaillé sur une branche, puis a ouvert une pull request. Le pipeline s'est lancé automatiquement sur cette PR : les tests des trois composants, puis un build des images Docker sans publication. On a donc su avant de fusionner que le code et les images étaient bons. »

> « La fonctionnalité modifie le modèle de données : une nouvelle colonne `motif_interdiction` sur la table des voies. Ce changement est un script de migration Flyway versionné avec le code. Il sera appliqué automatiquement au déploiement, sans toucher aux données existantes. »

> « Ce code est déjà sur `master`, mais rien n'est déployé : chez nous, seule une release, c'est-à-dire un tag de version, part en production. »

## Étape 3 : mettre en production (≈ 30 s)

**Faire** : dans le terminal, sur `master`, lancer les deux commandes :

```powershell
git tag v1.2.0
```
```powershell
git push origin v1.2.0
```

Puis basculer sur l'onglet **Actions** : un nouveau run apparaît pour `v1.2.0`.

**Dire**
> « Je crée la version 1.2.0 et je l'envoie. Je n'ai rien d'autre à faire : le pipeline démarre tout seul. Il va tester, construire les images, les publier puis déployer. »

## Étape 4 : pendant le pipeline (le temps du run)

C'est le moment de montrer **les retours et les rapports**.

**Faire**, dans l'ordre :
1. Ouvrir le run : montrer les jobs et leurs dépendances (3 jobs de tests en parallèle → build → deploy).
2. Quand un job de tests est fini : ouvrir son log, aller à l'étape **« Résumé »** (nombre de tests, échecs, couverture).
3. En bas du run : la liste des **artefacts** (`frontend-reports`, `realtime-api-reports`, `rest-api-reports`). Si possible, ouvrir un rapport de couverture HTML téléchargé à l'avance.
4. Job **Build and push images** : l'étape « Check release tag » (format du tag + commit présent sur `master`), puis les images publiées.
5. Forgejo › **Paquets** : `front`, `realtime-api` et `rest-api`, chacun avec ses versions (`v1.0.0` … `v1.2.0`, `latest`).

**Dire**
> « Les trois composants sont testés en parallèle. Le front avec Jest, l'API Spring avec JUnit et une mesure de couverture JaCoCo. L'API Flask avec pytest, sur de vraies bases MariaDB, MongoDB et Redis, lancées pour le test. »

> « Chaque job se termine par un résumé lisible, et publie ses rapports (résultats JUnit et couverture HTML), même en cas d'échec. Si un seul test échoue, rien n'est publié et la production ne bouge pas. »

> « Une fois les tests verts, le pipeline vérifie que le tag est valide et qu'il est bien sur `master`. Ensuite il construit les trois images avec le numéro de version inscrit dedans, et les publie dans le registre de Forgejo. Toutes les versions restent disponibles, donc on peut redéployer n'importe laquelle. »

> « Les dépendances npm, pip et Maven sont mises en cache entre les runs : l'installation du front est passée de plusieurs minutes à une dizaine de secondes. »

## Étape 5 : le déploiement (≈ 2 min)

**Faire**
- Ouvrir le job **Deploy and smoke test** : les étapes pull → up → **Smoke test**.
- Dans le log du smoke test, montrer :
  - les 7 services `healthy` ;
  - `schéma MariaDB (Flyway)... OK (version 2)` ;
  - les contrôles `= v1.2.0`.

**Dire**
> « Le déploiement récupère les nouvelles images et relance uniquement les conteneurs de l'application. Les bases ne sont pas recréées, donc les données restent en place. Au démarrage, l'API Spring applique la migration V2. »

> « Ensuite, un smoke test vérifie que la production fonctionne vraiment : tous les services en bonne santé, les connexions entre eux, les secrets montés, le schéma de la base en version 2, les URLs qui répondent, et la bonne version sur chaque conteneur. S'il échoue, le job est rouge et les logs des conteneurs sont affichés. »

## Étape 6 : la version N+1 (≈ 3 min)

**Faire**
1. Onglet opérateur : **recharger** la page. En bas à droite : `My Train Auto History — front v1.2.0 · API v1.2.0`. Recharger aussi l'onglet `/api/v1/version` : `"version":"v1.2.0"`.
2. Montrer que **les données sont toujours là** : mêmes voies, rames, tâches et historique.
3. Cliquer sur « Interdire » sur la **voie 5** : la fenêtre de saisie du motif s'ouvre. Saisir `travaux caténaire`, puis valider.
4. Le motif s'affiche sous « Voie 5 : Interdite ».
5. Onglet technicien : **recharger**, le motif est visible aussi.
6. (Si le temps le permet) « Autoriser » la voie 5 : le motif disparaît.

**Dire**
> « La version 1.2.0 est en production, sans aucune intervention manuelle. Les données de la version précédente sont intactes. »

> « La nouvelle fonctionnalité : l'opérateur indique pourquoi il interdit une voie, et ce motif est visible par les techniciens. Elle touche toutes les couches : l'interface React, l'API Flask, l'entité Java et le modèle de données. »

## Étape 7 (facultative) : la preuve en base

**Faire** : montrer l'historique des migrations (une seule commande, à copier telle quelle) :

```powershell
docker exec forgejo-docker-in-docker-1 docker exec logisticotrain-prod-sqldatabase-1 sh -c 'MYSQL_PWD=$(cat /run/secrets/sql_root_password) mariadb -uroot logisticotrain -e "SELECT installed_rank, version, description, type, success FROM flyway_schema_history"'
```

Résultat attendu : `1` (BASELINE), `1.1` (drop legacy tables) et **`2` (voie motif interdiction)**.

**Dire**
> « Flyway garde la liste des migrations appliquées. Chaque script ne passe qu'une fois. La prochaine version n'aura qu'à ajouter un `V3`. »

## Conclusion (≈ 30 s)

> « Pour résumer : un développeur pousse son code sur une branche, ouvre une PR, et le pipeline le teste et vérifie que les images se construisent. Quand on veut livrer, on pose un tag de version. Le pipeline teste, construit, publie, déploie et vérifie la production, et chaque étape produit un rapport consultable. »

---

## Si quelque chose se passe mal

| Problème | Que faire | Que dire |
|---|---|---|
| Un test échoue dans le run | Ouvrir le résumé du job et l'artefact de rapport | « C'est exactement le rôle du pipeline : la version n'est pas publiée et la prod reste en 1.1.1. » Puis passer au plan B. |
| Le run ne démarre pas | Vérifier dans Actions que le runner est en ligne. Sinon, relancer le runner depuis `..\Forgejo` : `docker compose restart runner` | — |
| Le run est trop long | Commenter les rapports d'un run précédent pendant l'attente | Expliquer le rôle du cache et le fait que les tests tournent en parallèle |
| Le déploiement échoue | Montrer l'étape « Logs on failure » (logs des conteneurs), puis passer au plan B | « Le smoke test a détecté le problème et le job est rouge : on le voit tout de suite. Pour revenir en arrière, on relance le pipeline du tag `v1.1.1`. » |
| Erreur 500 juste après le déploiement | Recharger la page (première requête après redémarrage) | — |
| Rien ne marche | **Plan B** : la vidéo de la répétition, et le run vert `v1.2.0` de la répétition dans Actions | — |

## Questions probables et réponses courtes

| Question | Réponse |
|---|---|
| **Pourquoi Forgejo et pas GitLab ?** | Autorisé par le professeur. Forgejo est léger, auto-hébergeable et intègre Git, CI/CD et registre d'images. Ses workflows ont la même syntaxe que GitHub Actions ; les concepts (runner, jobs, artefacts, registre) sont les mêmes que GitLab. |
| **Pourquoi déployer seulement sur un tag ?** | Une mise en production doit être une décision explicite et versionnée. On sait toujours quelle version tourne, et on peut redéployer une version précédente. |
| **Comment revenir en arrière ?** | Relancer le pipeline du tag précédent : ses images sont toujours dans le registre. La migration V2 n'ajoute qu'une colonne facultative, donc l'ancienne version démarre sur la nouvelle base. |
| **Et si une migration casse ?** | Flyway l'enregistre en échec, l'API ne démarre pas, le smoke test échoue et le job est rouge. Avant cela, les tests de l'API Flask rejouent toutes les migrations sur une vraie MariaDB : une migration invalide est donc bloquée dès la PR. |
| **Où sont les secrets ?** | Le jeton du registre est un secret Forgejo. Les mots de passe de l'application sont envoyés dans un volume de configuration au déploiement. Les sortir complètement du dépôt fait partie des améliorations prévues. |
| **Pourquoi la prod tourne dans le même Docker que la CI ?** | C'est un choix de POC, pour tout faire tenir sur une machine. En entreprise, on déploierait sur un serveur séparé, éventuellement avec un environnement de pré-production. |
| **Et après ?** | Lint (ESLint, ruff), scan de sécurité des images (Trivy), qualité de code (SonarQube), environnement de staging, validation manuelle avant la prod, notifications. |
