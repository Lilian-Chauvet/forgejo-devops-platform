@echo off
REM ==============================================================================
REM Chargement du jeu de donnees de demo dans la PRODUCTION LogisticoTrain (dind)
REM
REM Les rames ne se creent que par le flux WebSocket du conducteur : le jeu de
REM demo est donc insere directement dans les bases de la prod.
REM   - MariaDB : ..\Logisticotrain\deploy\demo\demo-data.sql
REM               (6 voies, 3 rames, 6 taches ; colonnes de V1 seulement,
REM                chargeable sur la v1.1.x comme sur la v1.2.0)
REM   - MongoDB : ..\Logisticotrain\deploy\demo\demo-history.js
REM               (historique des actions coherent avec les rames)
REM
REM Idempotent : relance sans doublon (INSERT IGNORE cote SQL, collection
REM "actions" videe puis remplie cote Mongo).
REM
REM Les fichiers sont lus dans le depot LogisticoTrain voisin et passes aux
REM conteneurs par l'entree standard (le dind ne voit pas les fichiers de l'hote).
REM Les mots de passe root sont lus dans /run/secrets des conteneurs.
REM
REM A lancer depuis n'importe ou, Forgejo demarre et la prod deployee
REM (le schema doit exister : wsapi a applique les migrations Flyway).
REM Variable facultative : PROJECT (defaut : logisticotrain-prod)
REM ==============================================================================
setlocal
cd /d "%~dp0"

if "%PROJECT%"=="" set PROJECT=logisticotrain-prod
set DEMO_DIR=..\Logisticotrain\deploy\demo

if not exist "%DEMO_DIR%\demo-data.sql" (
    echo [ERREUR] %DEMO_DIR%\demo-data.sql introuvable : le depot LogisticoTrain doit etre a cote de ce dossier.
    exit /b 1
)
if not exist "%DEMO_DIR%\demo-history.js" (
    echo [ERREUR] %DEMO_DIR%\demo-history.js introuvable.
    exit /b 1
)

echo [1/3] MariaDB : voies, rames et taches...
docker compose exec -T docker-in-docker docker exec -i %PROJECT%-sqldatabase-1 sh -c "MYSQL_PWD=$(cat /run/secrets/sql_root_password) mariadb -uroot --default-character-set=utf8mb4 logisticotrain" < "%DEMO_DIR%\demo-data.sql"
if errorlevel 1 (
    echo [ERREUR] Chargement MariaDB en echec.
    exit /b 1
)

echo [2/3] MongoDB : historique des actions...
docker compose exec -T docker-in-docker docker exec -i %PROJECT%-nosqldatabase-1 sh -c "mongosh --quiet --authenticationDatabase admin -u root -p \"$(cat /run/secrets/mongo_root_password)\" --file /dev/stdin" < "%DEMO_DIR%\demo-history.js"
if errorlevel 1 (
    echo [ERREUR] Chargement MongoDB en echec.
    exit /b 1
)

echo [3/3] Verification...
docker compose exec -T docker-in-docker docker exec %PROJECT%-sqldatabase-1 sh -c "MYSQL_PWD=$(cat /run/secrets/sql_root_password) mariadb -uroot logisticotrain -e 'SELECT (SELECT COUNT(*) FROM voies) AS voies, (SELECT COUNT(*) FROM rames) AS rames, (SELECT COUNT(*) FROM taches) AS taches'"

echo.
echo Jeu de demo charge : http://localhost:8088
exit /b 0
