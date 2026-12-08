# Le pipeline CI/CD de LogisticoTrain

> Les autres fiches : [1 - Avant la démo](1-AVANT-LA-DEMO.md) · [3 - Le déroulé de la démo](3-DEROULE-DEMO.md)

Le pipeline est défini dans un seul fichier, `.forgejo/workflows/forgejo-ci.yaml`. Il est exécuté par **Forgejo Actions**, l'équivalent de GitLab CI/CD (Forgejo a été autorisé à la place de GitLab).

## 1. L'infrastructure

```mermaid
flowchart LR
    dev[Poste du développeur<br/>git push / git tag]

    subgraph hote[Machine hôte : Docker Desktop]
        forgejo[forgejo :3000<br/>dépôt Git, interface, Actions,<br/>registre d'images]
        runner[forgejo-runner<br/>récupère les jobs<br/>+ serveur de cache]

        subgraph dind[docker-in-docker : démon Docker isolé]
            jobs[Conteneurs des jobs<br/>tests, build, deploy]
            subgraph prod[Production : projet logisticotrain-prod]
                front[front nginx + React :8088]
                apis[restapi Flask · wsapi Spring]
                bdd[MariaDB · MongoDB · Redis · RabbitMQ]
            end
        end
    end

    dev -->|push| forgejo
    forgejo -->|jobs à exécuter| runner
    runner -->|lance| jobs
    jobs -->|push / pull des images| forgejo
    jobs -->|docker compose up| prod
    utilisateur[Navigateur] -->|http://localhost:8088| front
```

| Brique | Rôle |
|---|---|
| **Forgejo** (http://localhost:3000) | Héberge le dépôt Git, les PR, l'interface des pipelines et le **registre d'images Docker** (`forgejo.local:3000/root/...`). |
| **forgejo-runner** | Attend les jobs que Forgejo lui envoie et les lance, chacun dans un conteneur. Il sert aussi de **serveur de cache** (dépendances npm, pip, Maven). |
| **docker-in-docker (dind)** | Un démon Docker séparé de celui du PC, dans lequel tournent les jobs **et** la production. |
| **Images de CI** | `ci-java`, `ci-python` et `ci-docker` : des images préparées avec les outils nécessaires (Java + Maven, Python, CLI Docker + compose). |

Choix à assumer à l'oral : la prod tourne dans le même dind que les jobs. C'est simple pour un POC sur une seule machine. En entreprise, on déploierait sur une machine séparée.

## 2. Quel événement lance quoi ?

```mermaid
flowchart TD
    E1[Pull request<br/>vers develop ou master] --> T
    E2[Push sur develop] --> T
    E3[Push d'un tag vX.Y.Z] --> T
    E4[Lancement manuel] --> T
    E5[Push sur master] -.->|aucun pipeline| X((rien))

    T[Tests<br/>front · RealtimeAPI · RESTApi]
    T -->|PR, develop| BC[Docker build check<br/>les images se construisent,<br/>sans les publier]
    T -->|tag vX.Y.Z| BI[Build and push images<br/>publiées dans le registre]
    BI --> DE[Deploy and smoke test<br/>mise en production]
    T -->|manuel sur master| MA[Récupération des artefacts]
```

| Événement | Tests | Build check | Publication des images | Déploiement |
|---|:---:|:---:|:---:|:---:|
| PR vers `develop` ou `master` | ✅ | ✅ | — | — |
| Push sur `develop` | ✅ | ✅ | — | — |
| Push sur `master` | — | — | — | — |
| **Push d'un tag `vX.Y.Z`** | ✅ | — | ✅ | ✅ |
| Lancement manuel | ✅ | — | — | — |

**À retenir : seul un tag de release met en production.** Un merge sur `master` ne déploie rien. On décide explicitement de livrer en posant un numéro de version.

## 3. Le pipeline d'une release (tag `v1.2.0`)

```mermaid
flowchart LR
    tag([git push origin v1.2.0])

    subgraph s1[Étape 1 : tests, en parallèle]
        F[Frontend - tests<br/>Jest]
        R[RealtimeAPI - Maven tests<br/>JUnit + JaCoCo]
        P[RESTApi - tests<br/>pytest sur vraies bases]
    end

    subgraph s2[Étape 2 : images]
        B[Build and push images<br/>front · realtime-api · rest-api<br/>tags v1.2.0 + latest]
    end

    subgraph s3[Étape 3 : production]
        D[Deploy and smoke test]
    end

    tag --> F & R & P
    F & R & P -->|les 3 sont verts| B
    B --> D
    D --> ok([v1.2.0 en prod<br/>http://localhost:8088])
```

Si un seul test échoue, le pipeline s'arrête : **aucune image n'est publiée et la prod ne bouge pas**.

## 4. Les jobs en détail

### Les 3 jobs de tests (lancés en parallèle)

| Job | Image | Ce qu'il fait | Rapports (artefact) |
|---|---|---|---|
| **Frontend - tests** | `node:22` | `npm ci` (dépendances en cache), puis tests **Jest** des composants React et des modèles | `frontend-reports` : `junit.xml` + couverture HTML |
| **RealtimeAPI - Maven tests** | `ci-java` | `mvn test` : tests **JUnit** de l'API Spring. Les tests JPA tournent sur une base HSQLDB en mémoire, les tests Mongo sur un MongoDB embarqué | `realtime-api-reports` : rapports Surefire + couverture **JaCoCo** |
| **RESTApi - tests** | `ci-python` + services `mariadb`, `mongo`, `redis` | Tests d'intégration **pytest** de l'API Flask sur de **vraies bases**. Le schéma MariaDB est créé en rejouant les migrations Flyway, donc le code est testé contre le schéma réellement déployé | `rest-api-reports` : JUnit XML + couverture HTML |

Chaque job se termine par un **résumé lisible** en fin de log (script `.forgejo/scripts/test-summary.sh`) :

```
================================================================
 Résumé - RESTApi (pytest)
================================================================
 Tests      : 51 tests, 51 réussi(s), 0 échec(s), 0 erreur(s), 0 ignoré(s)
 Statut     : OK
 Couverture : 87.0 % des lignes
 Rapports   : artefact « rest-api-reports » (JUnit XML + couverture HTML)
================================================================
```

Les rapports sont publiés **même si les tests échouent**, pour pouvoir analyser l'échec.

### Manual - retrieve pipeline artifacts (lancement manuel sur `master`)

Ce job ne tourne que si on lance le pipeline **à la main** (Actions › « Run workflow ») sur la branche `master`. Il attend la fin des 3 jobs de tests, puis :

1. **télécharge** leurs 3 artefacts (`frontend-reports`, `realtime-api-reports`, `rest-api-reports`) ;
2. **liste** les fichiers récupérés ;
3. **échoue** si l'un des artefacts est vide.

Il montre deux choses : un job peut récupérer les rapports produits par d'autres jobs (partage d'artefacts entre jobs), et un pipeline peut être déclenché manuellement, par exemple pour régénérer les rapports sans pousser de code. Il ne publie rien et ne déploie rien.

### Docker - build check (PR et `develop`)

Ce job construit les 3 images **sans les publier**. Un Dockerfile cassé est ainsi détecté dès la PR, et pas le jour de la release. Les images de contrôle sont supprimées à la fin du job.

### Build and push images (tag uniquement)

1. **Contrôle du tag** :
   - le format doit être `vX.Y.Z` ;
   - le commit tagué doit être **sur `master`**, sinon la release est refusée.
2. Construction des 3 images, avec la version inscrite dedans (`APP_VERSION`, affichée en bas à droite de chaque page de l'application et renvoyée par `/api/v1/version`).
3. Publication dans le registre Forgejo, sous deux tags : `v1.2.0` et `latest`.

| Image | Contenu |
|---|---|
| `front` | build React (webpack) servi par **nginx**, qui fait aussi reverse proxy vers les API |
| `realtime-api` | jar Spring Boot sur une JRE 21 : WebSocket temps réel + **migrations Flyway** |
| `rest-api` | API Flask (Python 3.11) |

### Deploy and smoke test (tag uniquement)

```mermaid
sequenceDiagram
    participant J as Job deploy
    participant R as Registre Forgejo
    participant P as Prod (dind)

    J->>P: envoie la configuration et les secrets (deploy/upload-config.sh)
    J->>R: docker compose pull (images v1.2.0)
    J->>P: docker compose up --wait
    Note over P: wsapi démarre et applique les migrations Flyway (V2)<br/>les bases et leurs données ne sont pas recréées
    P-->>J: tous les services sont « healthy »
    J->>P: smoke test (tests/test-orchestration.sh)
    P-->>J: OK, ou KO avec les logs des conteneurs
```

Le **smoke test** vérifie que la prod fonctionne vraiment après le déploiement :

| Étape | Vérification |
|---|---|
| 1 | le fichier compose est valide |
| 2 | les 7 services sont `healthy` |
| 3 | les services se joignent entre eux (API → bases, API → broker, front → API) |
| 3b | les secrets et la configuration sont bien montés |
| 3c | **schéma de la base** : aucune migration en échec, version du schéma affichée |
| 4 | les URLs répondent à travers nginx (`/health`, `/`, `/api/v1/...`, `/wsapi/...`) |
| 5 | chaque conteneur tourne bien l'image `v1.2.0`, et l'API renvoie `v1.2.0` |

Rapport : artefact `deploy-report` (sortie du smoke test, état des services).

## 5. Les migrations de la base (Flyway)

Le schéma MariaDB évolue avec des scripts versionnés, appliqués automatiquement au démarrage de `wsapi` :

```mermaid
flowchart LR
    V1[V1 : init<br/>voies, rames, taches] --> V11[V1.1<br/>suppression des<br/>anciennes tables] --> V2[V2 : v1.2.0<br/>voies.motif_interdiction]
```

- Chaque script n'est appliqué **qu'une fois**. Flyway garde la liste des scripts déjà appliqués dans la table `flyway_schema_history`.
- Les données existantes sont **conservées** : V2 ne fait qu'ajouter une colonne qui peut rester vide (`NULL`).
- Retour arrière possible : une API v1.1.1 démarre sur une base en V2, elle ignore simplement la nouvelle colonne.
- Les deux API (Flask et Spring) utilisent les mêmes tables. Au démarrage, Spring vérifie que le schéma correspond à son modèle (`ddl-auto=validate`).

## 6. Les autres briques utilisées

| Brique | Rôle dans le pipeline |
|---|---|
| **Docker / Docker Compose** | images multi-stage légères, compose de dev (`docker-compose.yml`) et de prod (`docker-compose.prod.yml`) |
| **Registre Forgejo** | stocke les images versionnées : on peut redéployer n'importe quelle version |
| **Cache du runner** | évite de retélécharger npm, pip et Maven à chaque run (`npm ci` passe de plusieurs minutes à ~10 s) |
| **Flyway** | migrations du schéma, versionnées avec le code |
| **Jest · JUnit/JaCoCo · pytest/coverage** | tests et couverture des 3 composants |
| **Secrets Forgejo** | `REGISTRY_TOKEN`, pour publier et récupérer les images sans mot de passe dans le code |
| **Scripts `..\Forgejo\*.bat`** | sauvegarde, restauration et chargement des données de la prod |

## 7. Où regarder dans Forgejo

| Je veux voir… | Où |
|---|---|
| les pipelines | dépôt › **Actions** |
| le résumé des tests | un job de tests › fin du log, étape « Résumé » |
| les rapports HTML de couverture | un run › **Artefacts** (en bas de page) › télécharger, puis ouvrir `index.html` |
| les images publiées | profil `root` › **Paquets** › `front`, `realtime-api`, `rest-api` |
| la CI d'une PR | la PR › onglet des vérifications |
