# Avant la démo : ce qu'il reste à faire

> Les autres fiches : [2 - Le pipeline](2-PIPELINE.md) · [3 - Le déroulé de la démo](3-DEROULE-DEMO.md)

## Où on en est

| | État |
|---|---|
| Code de la version N+1 (motif d'interdiction d'une voie) | ✅ fini et testé, sur la branche `feature/motif-interdiction` |
| Prod (http://localhost:8088) | ⚠️ tourne en `v1.1.1`, mais **les bases sont vides** |
| Sauvegarde de la prod (`..\Forgejo\backup\prod\`) | ⚠️ **périmée** : bases vides de la v1.0.0, avec les anciennes tables |
| Répétition complète | ❌ pas encore faite |
| Plan B (vidéo) | ❌ pas encore fait |

L'objectif : le jour J, la prod tourne en **v1.1.1 avec des données**, `master` contient déjà la fonctionnalité, et il ne reste qu'**une seule action** à faire devant le jury : pousser le tag `v1.2.0`.

```mermaid
flowchart LR
    A[1. Pousser develop] --> B[2. PR feature → develop<br/>CI verte, merge]
    B --> C[3. Merge develop → master]
    C --> D[4. Données de démo<br/>+ sauvegarde « N »]
    D --> E[5. Répétition<br/>tag v1.2.0]
    E --> F[6. Retour à l'état N]
    F --> G[7. Plan B + TO_DO]
    G --> H((Prêt))
```

---

## 0. Si Forgejo a été exporté puis réimporté

Si tu remontes Forgejo à partir de la sauvegarde (autre machine, ou après un `docker compose down -v`) :

1. Restaurer Forgejo, puis le démarrer : voir `..\Forgejo\README.md`, section « Installer / récupérer le projet ».
2. Remettre la prod en route : section « Relancer la production » du même README.
3. Vérifier que tout répond :
   - http://localhost:3000 : Forgejo ;
   - http://localhost:8088 : l'application, avec `front v1.1.1 · API v1.1.1` en bas à droite de la page.

Sur la même machine, avec un simple `docker compose down` puis `up -d` (**sans `-v`**), il n'y a rien à faire : la prod redémarre toute seule, avec ses données.

## 1. Pousser `develop`

Aujourd'hui, la branche `develop` de Forgejo a **8 commits de retard** : la tienne, en local, est au même niveau que `master`. Sans ce push, la PR du lot 8 contiendrait aussi tout le lot 6.

```powershell
git checkout develop
```
```powershell
git push origin develop
```

## 2. PR `feature/motif-interdiction` → `develop`

1. Dans Forgejo, ouvrir une PR de `feature/motif-interdiction` vers `develop`.
2. Attendre que son pipeline soit vert : 3 jobs de tests + `Docker - build check`.
3. Merger la PR.

Cette PR et son pipeline vert seront montrés pendant la démo : **ne pas la supprimer**.

## 3. Merge `develop` → `master`

Faire une PR `develop` → `master` (le pipeline de PR rejoue les tests et le build check), puis la merger. Un push direct sur `master` ne lance **aucun** pipeline.

À partir de là, **plus rien ne doit entrer dans `develop` ni dans `master`** avant la démo : tout ce qui y entrerait partirait dans la v1.2.0.

## 4. Données de démo + sauvegarde de l'état « N »

La prod doit tourner en `v1.1.1`. Depuis le dossier `..\Forgejo` :

```powershell
.\seed-prod.bat
```
```powershell
.\backup-prod.bat
```

Le premier script charge 6 voies, 3 rames, 6 tâches et leur historique. Le second **remplace la sauvegarde périmée** par cet état « N ».

Vérifier dans l'application (http://localhost:8088) :
- **opérateur** : les voies 1 et 2 sont occupées, la 3 est interdite, les 4 à 6 sont libres ;
- **une rame** : ses tâches et son historique s'affichent.

> Juste après `backup-prod.bat`, la première requête de l'API REST peut échouer une fois : recharger la page.

## 5. Répétition complète (chronométrée)

Suivre [le déroulé de la démo](3-DEROULE-DEMO.md) **en entier**, chronomètre en main, et noter :

- la durée du pipeline du tag, de `git push` jusqu'à la fin du job `deploy` ;
- ce qui a coincé.

Contrôles à faire après le déploiement :

| Contrôle | Attendu |
|---|---|
| Version, en bas à droite de la page (et http://localhost:8088/api/v1/version) | `front v1.2.0 · API v1.2.0` |
| Données de l'étape 4 | toutes là |
| Job `deploy`, étape « Smoke test » | `schéma MariaDB (Flyway)... OK (version 2)` |
| `flyway_schema_history` | BASELINE 1, 1.1, **2** |
| Interdire la voie 5 avec un motif | motif affiché, aussi dans la vue technicien |

## 6. Revenir à l'état « N » après la répétition

Pour pouvoir rejouer la démo, depuis `..\Forgejo` :

1. Remettre les données de l'état « N » :
   ```powershell
   .\restore-prod.bat
   ```
2. Remettre les images `v1.1.1` : dans Forgejo › Actions, ouvrir le run du tag `v1.1.1` et le **relancer**.
   - La v1.1.1 démarre sans problème sur une base déjà en V2 : la colonne en plus est ignorée et Flyway tolère une migration « future ».
3. Redémarrer l'API REST, qui garde sinon des connexions vers l'ancienne instance de MariaDB :
   ```powershell
   docker exec forgejo-docker-in-docker-1 docker restart logisticotrain-prod-restapi-1
   ```
4. Supprimer le tag `v1.2.0`, en local et sur Forgejo :
   ```powershell
   git tag -d v1.2.0
   ```
   ```powershell
   git push origin :refs/tags/v1.2.0
   ```
5. Vérifier http://localhost:8088 : `front v1.1.1 · API v1.1.1` en bas à droite, données de démo présentes, aucun motif sur les voies.

`master` ne bouge pas : la fonctionnalité y reste, seul le tag sera reposé le jour J.

## 7. Plan B et finitions

- [ ] **Vidéo** de la répétition complète, de la version N jusqu'à la version N+1 avec la fonctionnalité.
- [ ] Garder dans Forgejo le **run vert du tag `v1.2.0`** de la répétition, pour pouvoir le montrer si le run en direct échoue.
- [ ] `TO_DO.md` : cocher la validation du lot 6 et noter la durée du pipeline.
- [ ] Le jour J, **avant de passer** :
  - Forgejo démarré, pipelines terminés (aucun job en cours) ;
  - prod en `v1.1.1` avec ses données ;
  - onglets ouverts (voir la préparation dans [le déroulé](3-DEROULE-DEMO.md)).

## Ce qui n'est pas bloquant

Il reste des améliorations dans `TO_DO.md` (secrets, lint, Trivy, environnement de staging…). Elles ne sont **pas nécessaires** pour la démo, mais elles fournissent des réponses aux questions du type « et si c'était à refaire ? ».
