@echo off
rem Removes SmartRecruit from the local cluster, including its data (namespace smartrecruit).
set "PATH=%LOCALAPPDATA%\Kiri\bin;%PATH%"
cd /d "%~dp0"
choice /m "Delete SmartRecruit and all its data from the cluster"
if errorlevel 2 exit /b 0
kubectl delete -k kubernetes/overlays/local
