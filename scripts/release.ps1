<#
.SYNOPSIS
  Publishes a SmartRecruit release to the AWS cluster (exactly what the pipelines do) and waits for the result.
  The server checks S3 every 2 minutes, deploys with helm --atomic and writes a status file.
.EXAMPLE
  .\scripts\release.ps1                       build + push both repos at their current commits, publish both
  .\scripts\release.ps1 -SkipBuild            images already in ECR for these commits
  .\scripts\release.ps1 -Component backend    backend only (charts + 8 services)
#>
param(
  [ValidateSet('both', 'backend', 'frontend')][string]$Component = 'both',
  [switch]$SkipBuild,
  [switch]$AllowDirty,
  [int]$TimeoutMinutes = 30
)
. "$PSScriptRoot\aws-env.ps1"
foreach ($path in @($SR_REPO, $SR_FRONTEND)) {
  if (-not $AllowDirty -and (& git -C $path status --porcelain)) { throw "$path has uncommitted changes: commit them first" }
}
$backendTag = (& git -C $SR_REPO rev-parse HEAD | Out-String).Trim()
$frontendTag = (& git -C $SR_FRONTEND rev-parse HEAD | Out-String).Trim()
$id = Get-Date -Format 'yyyyMMddHHmmss'

if (-not $SkipBuild) {
  $only = @()
  if ($Component -eq 'frontend') { $only = @('frontend') }
  if ($Component -eq 'backend') { $only = @('identity-service', 'recruitment-service', 'candidate-ai-service', 'subscription-service', 'interview-service', 'notification-service', 'analytics-service', 'api-gateway') }
  if ($only) { & "$PSScriptRoot\build-images.ps1" -Target ecr -Only $only -AllowDirty:$AllowDirty }
  else { & "$PSScriptRoot\build-images.ps1" -Target ecr -AllowDirty:$AllowDirty }
}

function Write-Marker($name, $value) {
  $file = Join-Path $env:TEMP "smartrecruit-$name.txt"
  [IO.File]::WriteAllText($file, $value, (New-Object Text.ASCIIEncoding))
  & aws s3 cp $file "s3://$SR_BUCKET/release/$name" --only-show-errors
  if ($LASTEXITCODE -ne 0) { throw "could not publish release/$name" }
}

function Wait-Status($name, $tag) {
  $key = "status/$name-$tag-$id.json"
  $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
  Write-Host "waiting for s3://$SR_BUCKET/$key (the server checks every 2 minutes)"
  while ((Get-Date) -lt $deadline) {
    $json = & aws s3 cp "s3://$SR_BUCKET/$key" - 2>$null
    if ($LASTEXITCODE -eq 0 -and $json) {
      $status = ($json | Out-String) | ConvertFrom-Json
      Write-Host ($json | Out-String)
      if ($status.result -eq 'success') { return }
      throw "$name deployment failed: $($status.message). Helm rolled back to the previous version."
    }
    Start-Sleep -Seconds 20
  }
  throw "no result for $name after $TimeoutMinutes minutes: check the server (journalctl -u smartrecruit-sync)"
}

if ($Component -ne 'frontend') {
  $bundle = Join-Path $env:TEMP 'smartrecruit-release.tgz'
  & tar -czf $bundle -C $SR_REPO charts infra/aws/server/deploy.sh
  if ($LASTEXITCODE -ne 0) { throw 'could not package the charts' }
  & aws s3 cp $bundle "s3://$SR_BUCKET/bundles/$backendTag.tgz" --only-show-errors
  & aws s3 cp (Join-Path $SR_REPO 'infra\aws\server\deploy.sh') "s3://$SR_BUCKET/deploy.sh" --only-show-errors
  Write-Marker 'backend' "$backendTag@$id"
  Wait-Status 'backend' $backendTag
}
if ($Component -ne 'backend') {
  Write-Marker 'frontend' "$frontendTag@$id"
  Wait-Status 'frontend' $frontendTag
}
Write-Host "Release done. Check it: .\scripts\smoke-test.ps1" -ForegroundColor Green
