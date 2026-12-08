@echo off
REM ==============================================================================
REM Sauvegarde des donnees de la PRODUCTION LogisticoTrain (deployee dans le dind)
REM
REM Les volumes de la prod vivent dans le demon Docker du dind (volume forgejo_docker_data),
REM que la sauvegarde Forgejo (backup\data.tar.gz) ne contient pas.
REM Ce script archive les volumes de donnees dans backup\prod\<volume>.tar.gz :
REM   mariadb_data, mongo_data, redis_data
REM (rabbitmq_data n'est pas sauvegarde : il ne contient que l'etat du broker,
REM  le volume de config est regenere a chaque deploiement)
REM
REM Les bases sont arretees le temps de la copie (quelques secondes) pour avoir
REM une sauvegarde coherente, puis redemarrees.
REM
REM A lancer depuis n'importe ou, Forgejo demarre (docker compose up -d).
REM Variable facultative : PROJECT (defaut : logisticotrain-prod)
REM ==============================================================================
setlocal
cd /d "%~dp0"

if "%PROJECT%"=="" set PROJECT=logisticotrain-prod
set HELPER_IMAGE=alpine:3.20
set CONTAINERS=%PROJECT%-sqldatabase-1 %PROJECT%-nosqldatabase-1 %PROJECT%-redis-1
set RC=0

if not exist backup\prod mkdir backup\prod

echo [1/3] Arret des bases de la prod...
docker compose exec -T docker-in-docker docker stop %CONTAINERS% >nul 2>&1

echo [2/3] Archivage des volumes...
for %%V in (mariadb_data mongo_data redis_data) do call :backup_volume %%V

echo [3/3] Redemarrage des bases de la prod...
docker compose exec -T docker-in-docker docker start %CONTAINERS% >nul 2>&1

echo.
if not "%RC%"=="0" (
    echo [ERREUR] La sauvegarde a echoue.
    exit /b 1
)
echo Sauvegarde terminee :
dir /b backup\prod
exit /b 0

REM ---------- archive un volume : %1 = nom court (ex. mariadb_data) ----------
:backup_volume
set VOLUME=%PROJECT%_%1
docker compose exec -T docker-in-docker docker volume inspect %VOLUME% >nul 2>&1
if errorlevel 1 (
    echo   - %VOLUME% : absent, ignore
    goto :eof
)
echo   - %VOLUME% -^> backup\prod\%1.tar.gz
REM la redirection de cmd est binaire : l'archive sort du dind par stdout
docker compose exec -T docker-in-docker docker run --rm -v %VOLUME%:/v:ro %HELPER_IMAGE% tar -czf - -C /v . > backup\prod\%1.tar.gz
if errorlevel 1 (
    echo     echec de l'archivage
    set RC=1
)
goto :eof
