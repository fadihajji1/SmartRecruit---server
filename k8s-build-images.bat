@echo off
rem Builds every SmartRecruit image for Kubernetes (backend services + web app).
rem   k8s-build-images.bat              build with the local Docker/Kiri engine
rem   k8s-build-images.bat kind         also load the images into a kind cluster
rem   k8s-build-images.bat minikube     also load the images into minikube
setlocal enabledelayedexpansion
set "PATH=%LOCALAPPDATA%\Kiri\bin;%PATH%"
cd /d "%~dp0"
set "TAG=latest"
set "TARGET=%~1"
set "FRONT=%~dp0..\SmartRecruit-Stitch-Angular"

for %%S in (identity-service recruitment-service candidate-ai-service subscription-service interview-service notification-service analytics-service api-gateway) do (
  echo.
  echo === Building smartrecruit/%%S:%TAG%
  docker build -t smartrecruit/%%S:%TAG% --build-arg MODULE=services/%%S --build-arg APP_JAR=%%S . || goto :fail
  call :load smartrecruit/%%S:%TAG% || goto :fail
)

if exist "%FRONT%\Dockerfile" (
  echo.
  echo === Building smartrecruit/frontend:%TAG%
  docker build -t smartrecruit/frontend:%TAG% "%FRONT%" || goto :fail
  call :load smartrecruit/frontend:%TAG% || goto :fail
) else (
  echo Web app folder not found at %FRONT%: skipped the frontend image.
)

echo.
echo All images built. Next: k8s-deploy-local.bat
exit /b 0

:load
if /i "%TARGET%"=="kind" kind load docker-image %1 --name smartrecruit
if /i "%TARGET%"=="minikube" minikube image load %1
exit /b %errorlevel%

:fail
echo.
echo Build failed. Read the messages above.
exit /b 1
