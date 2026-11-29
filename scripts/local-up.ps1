<#
.SYNOPSIS
  SmartRecruit on a local kind cluster (Labs 1-4): kind + Traefik ingress + namespaces (Terraform) + images + Helm.
  Ingress (Lab 2):  http://smartrecruit.127.0.0.1.sslip.io:30080      NodePort (Lab 1): http://localhost:30081
.EXAMPLE
  .\scripts\local-up.ps1                 everything
  .\scripts\local-up.ps1 -SkipBuild      images already loaded
  .\scripts\local-up.ps1 -WithLogging    also the ELK stack (about 3 GB more memory)
#>
param([switch]$SkipBuild, [switch]$WithLogging)
$ErrorActionPreference = 'Continue'
$repo = Split-Path $PSScriptRoot -Parent
$env:Path = "D:\5emeGL\DevOps\tools;$env:LOCALAPPDATA\Kiri\bin;$env:Path"
function Check($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit $LASTEXITCODE)" } }

if (-not ((& kind get clusters) -contains 'smartrecruit')) {
  & kind create cluster --config (Join-Path $repo 'infra\kind\kind-config.yaml'); Check 'kind create cluster'
}
& kubectl config use-context kind-smartrecruit; Check 'kubectl context'

& helm repo add traefik https://traefik.github.io/charts --force-update | Out-Null
& helm upgrade --install traefik traefik/traefik --version 43.0.0 --namespace traefik --create-namespace `
  --set service.spec.type=NodePort --set ports.web.nodePort=30080 --set ports.websecure.nodePort=30443 `
  --set accessLog.enabled=true --wait --timeout 5m
Check 'Traefik'

& "$PSScriptRoot\tf.ps1" local-k8s init -input=false; Check 'terraform init (local-k8s)'
& "$PSScriptRoot\tf.ps1" local-k8s apply -auto-approve -input=false; Check 'terraform apply (local-k8s)'

if (-not $SkipBuild) { & "$PSScriptRoot\build-images.ps1" -Target kind; Check 'images' }

& helm upgrade --install smartrecruit (Join-Path $repo 'charts\smartrecruit') --namespace smartrecruit `
  -f (Join-Path $repo 'charts\smartrecruit\values-local.yaml') --wait --timeout 15m
Check 'helm upgrade smartrecruit'
if ($WithLogging) {
  & helm upgrade --install smartrecruit-logging (Join-Path $repo 'charts\smartrecruit-logging') --namespace logging `
    -f (Join-Path $repo 'charts\smartrecruit-logging\values-local.yaml') --wait --timeout 15m
  Check 'helm upgrade smartrecruit-logging'
}
& helm test smartrecruit --namespace smartrecruit; Check 'helm test'
Write-Host "`nIngress : http://smartrecruit.127.0.0.1.sslip.io:30080`nNodePort: http://localhost:30081`nAdmin   : admin@smartrecruit.tn / Admin@SmartRecruit2026" -ForegroundColor Green
