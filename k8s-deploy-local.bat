@echo off
rem Deploys SmartRecruit to the Kubernetes cluster kubectl points at, then opens it on http://localhost:8080
rem Run k8s-build-images.bat first.
setlocal
set "PATH=%LOCALAPPDATA%\Kiri\bin;%PATH%"
cd /d "%~dp0"

where kubectl >nul 2>nul || (echo kubectl was not found. Install it or enable Kubernetes in your container tool. & exit /b 1)
echo Cluster: & kubectl config current-context || exit /b 1

kubectl apply -k kubernetes/overlays/local || exit /b 1

echo.
echo Waiting for the data stores, then the services (the first start can take a few minutes)...
kubectl -n smartrecruit rollout status statefulset/postgres --timeout=300s
kubectl -n smartrecruit wait --for=condition=available deployment --all --timeout=600s

echo.
kubectl -n smartrecruit get pods
echo.
echo SmartRecruit: http://localhost:8080   (admin@smartrecruit.local / Admin@SmartRecruit2026)
echo Keep this window open. Press Ctrl+C to stop the port-forward; the cluster keeps running.
kubectl -n smartrecruit port-forward svc/frontend 8080:80
