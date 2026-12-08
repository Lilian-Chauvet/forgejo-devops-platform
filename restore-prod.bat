@echo off
REM ==============================================================================
REM Restauration des donnees de la PRODUCTION LogisticoTrain dans le dind
REM a partir de backup\prod\<volume>.tar.gz (cree par backup-prod.bat)
REM
REM - Si la prod tourne deja : ses bases sont arretees, leurs volumes remplaces
REM   par la sauvegarde, puis elles sont redemarrees.
REM - Sur une installation neuve : les volumes sont crees (avec les labels de
REM   docker compose) AVANT le premier deploiement ; le job "deploy" les reutilise
REM   et les bases ne sont pas reinitialisees.
REM
REM ATTENTION : les donnees actuelles des volumes restaures sont ecrasees.
REM A lancer Forgejo demarre (docker compose up -d).
REM Variable facultative : PROJECT (defaut : logisticotrain-prod)
REM ==============================================================================
setlocal
cd /d "%~dp0"

if "%PROJECT%"=="" set PROJECT=logisticotrain-prod
set HELPER_IMAGE=alpine:3.20
set CONTAINERS=%PROJECT%-sqldatabase-1 %PROJECT%-nosqldatabase-1 %PROJECT%-redis-1
set RC=0

if not exist backup\prod (
    echo [ERREUR] Dossier backup\prod introuvable : lancer d'abord backup-prod.bat
    exit /b 1
)

echo [1/3] Arret des bases de la prod (si elles existent)...
docker compose exec -T docker-in-docker docker stop %CONTAINERS% >nul 2>&1

echo [2/3] Restauration des volumes...
for %%V in (mariadb_data mongo_data redis_data) do call :restore_volume %%V

echo [3/3] Redemarrage des bases de la prod (si elles existent)...
docker compose exec -T docker-in-docker docker start %CONTAINERS% >nul 2>&1

echo.
if not "%RC%"=="0" (
    echo [ERREUR] La restauration a echoue.
    exit /b 1
)
echo Restauration terminee.
echo Si la prod n'est pas encore deployee : lancer le pipeline sur master
echo (Forgejo ^> LogisticoTrain ^> Actions ^> CI ^> Run workflow).
exit /b 0

REM ---------- restaure un volume : %1 = nom court (ex. mariadb_data) ----------
:restore_volume
set VOLUME=%PROJECT%_%1
if not exist backup\prod\%1.tar.gz (
    echo   - %VOLUME% : pas de sauvegarde, ignore
    goto :eof
)
echo   - backup\prod\%1.tar.gz -^> %VOLUME%
REM volume cree avec les labels compose pour que "docker compose up" le reprenne sans avertissement
docker compose exec -T docker-in-docker docker volume inspect %VOLUME% >nul 2>&1
if errorlevel 1 (
    docker compose exec -T docker-in-docker docker volume create --label com.docker.compose.project=%PROJECT% --label com.docker.compose.volume=%1 %VOLUME% >nul
)
REM la redirection de cmd est binaire : l'archive entre dans le dind par stdin
docker compose exec -T docker-in-docker docker run --rm -i -v %VOLUME%:/v %HELPER_IMAGE% sh -c "find /v -mindepth 1 -delete && tar -xzf - -C /v" < backup\prod\%1.tar.gz
if errorlevel 1 (
    echo     echec de la restauration
    set RC=1
)
goto :eof
