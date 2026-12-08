@echo off
setlocal

echo [1/3] Construction de l'image ci-java:1...
docker compose exec -T docker-in-docker docker build -t ci-java:1 - < ci/java.Dockerfile
if %errorlevel% neq 0 goto :error

echo [2/3] Construction de l'image ci-python:1...
docker compose exec -T docker-in-docker docker build -t ci-python:1 - < ci/python.Dockerfile
if %errorlevel% neq 0 goto :error

echo [3/3] Construction de l'image ci-docker:2...
docker compose exec -T docker-in-docker docker build -t ci-docker:2 - < ci/docker.Dockerfile
if %errorlevel% neq 0 goto :error

echo.
echo Affichage des images Docker disponibles :
docker compose exec docker-in-docker docker images

echo.
echo Termine avec succes !
pause
exit /b 0

:error
echo.
echo [ERREUR] La construction a echoue (code %errorlevel%). Arret du script.
pause
exit /b %errorlevel%
