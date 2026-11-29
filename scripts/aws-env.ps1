<#
.SYNOPSIS
  Loads the AWS Academy Learner Lab keys (aws-key.txt) and the DevOps tools into the CURRENT PowerShell session.
.DESCRIPTION
  Dot-source it:   . .\scripts\aws-env.ps1
  Every other script in this folder dot-sources it itself, so you only need it for manual aws/terraform/kubectl commands.
  The keys stay in this process only: nothing is written to ~/.aws, to Git or to the screen.
#>
param(
  [string]$KeyFile,
  [switch]$Quiet
)
$ErrorActionPreference = 'Continue'
$repo = Split-Path $PSScriptRoot -Parent
$workspace = Split-Path $repo -Parent
if (-not $KeyFile) { $KeyFile = Join-Path $workspace 'aws-key.txt' }

# course tools (kubectl, kind, helm, terraform) and Kiri's docker
foreach ($p in @('D:\5emeGL\DevOps\tools', "$env:LOCALAPPDATA\Kiri\bin")) {
  if ((Test-Path $p) -and ($env:Path -notlike "*$p*")) { $env:Path = "$p;$env:Path" }
}

# Terraform providers are large: keep them out of OneDrive
$env:TF_PLUGIN_CACHE_DIR = 'D:\5emeGL\tfcache'
New-Item -ItemType Directory -Force $env:TF_PLUGIN_CACHE_DIR | Out-Null
$env:TF_IN_AUTOMATION = '1'
$env:AWS_PAGER = ''

if (-not (Test-Path $KeyFile)) { throw "AWS key file not found: $KeyFile" }
$raw = Get-Content -Raw $KeyFile
foreach ($name in 'aws_access_key_id', 'aws_secret_access_key', 'aws_session_token') {
  if ($raw -match "(?m)^\s*$name\s*=\s*(\S+)") { Set-Item "env:$($name.ToUpper())" $Matches[1] }
  else { throw "$name is missing in $KeyFile" }
}
Remove-Item env:AWS_PROFILE -ErrorAction SilentlyContinue
$env:AWS_DEFAULT_REGION = 'us-east-1'
$env:AWS_REGION = 'us-east-1'

$identity = & aws sts get-caller-identity --output json 2>&1
if ($LASTEXITCODE -ne 0) {
  throw "AWS refused the keys in $KeyFile (Learner Lab session ended?). Start the lab, copy 'AWS Details > AWS CLI' into aws-key.txt and retry.`n$identity"
}
$global:SR_ACCOUNT = (($identity | Out-String) | ConvertFrom-Json).Account
$global:SR_REPO = $repo
$global:SR_WORKSPACE = $workspace
$global:SR_FRONTEND = Join-Path $workspace 'SmartRecruit-Stitch-Angular'
$global:SR_REGISTRY = "$($global:SR_ACCOUNT).dkr.ecr.us-east-1.amazonaws.com"
$global:SR_BUCKET = "smartrecruit-deploy-$($global:SR_ACCOUNT)"
if (-not $Quiet) { Write-Host "AWS account $($global:SR_ACCOUNT), us-east-1: keys loaded for this session" -ForegroundColor Green }
