<#
.SYNOPSIS
  Builds the SmartRecruit images (Java services, CV ML service + web app) with Docker/Kiri.
.EXAMPLE
  .\scripts\build-images.ps1 -Target ecr     tag = current commit SHA of each repo, pushed to Amazon ECR
  .\scripts\build-images.ps1 -Target kind    tag = local, loaded into the kind cluster "smartrecruit"
  .\scripts\build-images.ps1 -Target ecr -Only api-gateway,frontend
#>
param(
  [ValidateSet('ecr', 'kind', 'none')][string]$Target = 'ecr',
  [string]$Tag,
  [string[]]$Only,
  [switch]$AllowDirty
)
$ErrorActionPreference = 'Continue'
. "$PSScriptRoot\common.ps1"
$repo = $SR_REPO
$front = $SR_FRONTEND
if ($Target -eq 'ecr') { . "$PSScriptRoot\aws-env.ps1" -Quiet }
$services = 'identity-service', 'recruitment-service', 'candidate-ai-service', 'subscription-service',
            'interview-service', 'notification-service', 'analytics-service', 'api-gateway'

function Get-Tag($path) {
  if ($Tag) { return $Tag }
  if ($Target -ne 'ecr') { return 'local' }
  if (-not $AllowDirty -and (& git -C $path status --porcelain)) { throw "$path has uncommitted changes: commit first (or use -AllowDirty for a test)" }
  return (& git -C $path rev-parse HEAD | Out-String).Trim()
}
$backendTag = Get-Tag $repo
$frontendTag = Get-Tag $front
$prefix = ''
if ($Target -eq 'ecr') {
  $prefix = "$SR_REGISTRY/"
  # through cmd: the PowerShell 5.1 pipe alters the password
  & cmd /c "aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $SR_REGISTRY"
  if ($LASTEXITCODE -ne 0) { throw 'docker login to ECR failed' }
}
$env:DOCKER_BUILDKIT = '1'

function Publish($image) {
  if ($Target -eq 'ecr') { & docker push $image; if ($LASTEXITCODE -ne 0) { throw "push failed: $image" } }
  if ($Target -eq 'kind') { & kind load docker-image $image --name smartrecruit; if ($LASTEXITCODE -ne 0) { throw "kind load failed: $image" } }
}

foreach ($s in $services) {
  if ($Only -and ($Only -notcontains $s)) { continue }
  $image = "${prefix}smartrecruit/${s}:$backendTag"
  Write-Host "`n== $image" -ForegroundColor Cyan
  & docker build -t $image --build-arg "MODULE=services/$s" --build-arg "APP_JAR=$s" $repo
  if ($LASTEXITCODE -ne 0) { throw "build failed: $s" }
  Publish $image
}
if (-not $Only -or ($Only -contains 'cv-ml-service')) {
  $image = "${prefix}smartrecruit/cv-ml-service:$backendTag"
  Write-Host "`n== $image" -ForegroundColor Cyan
  & docker build -t $image (Join-Path $repo 'services/cv-ml-service')
  if ($LASTEXITCODE -ne 0) { throw 'build failed: cv-ml-service' }
  Publish $image
}
if (-not $Only -or ($Only -contains 'frontend')) {
  $image = "${prefix}smartrecruit/frontend:$frontendTag"
  Write-Host "`n== $image" -ForegroundColor Cyan
  & docker build -t $image $front
  if ($LASTEXITCODE -ne 0) { throw 'build failed: frontend' }
  Publish $image
  # deploy.sh uses "latest" for the web app when no frontend release exists yet (first backend release)
  if ($Target -eq 'ecr') {
    & docker tag $image "${prefix}smartrecruit/frontend:latest"
    Publish "${prefix}smartrecruit/frontend:latest"
  }
}
Write-Host "`nBACKEND_TAG=$backendTag  FRONTEND_TAG=$frontendTag" -ForegroundColor Green
