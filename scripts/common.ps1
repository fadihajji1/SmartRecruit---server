# Shared settings, dot-sourced by the other scripts: where tools and Terraform data live, and where the web app repository is.
# SMARTRECRUIT_HOME overrides the folder (it must not contain secrets that get synced: keep it out of OneDrive).
if ($env:SMARTRECRUIT_HOME) { $global:SR_HOME = $env:SMARTRECRUIT_HOME }
elseif (Test-Path 'D:\5emeGL\DevOps\tools') { $global:SR_HOME = 'D:\5emeGL' }
else { $global:SR_HOME = Join-Path $env:LOCALAPPDATA 'SmartRecruit' }
$global:SR_TOOLS = Join-Path $SR_HOME 'tools'
foreach ($p in @("$env:LOCALAPPDATA\Kiri\bin", (Join-Path $SR_HOME 'DevOps\tools'), $SR_TOOLS)) {
  if ((Test-Path $p) -and (($env:Path -split ';') -notcontains $p)) { $env:Path = "$p;$env:Path" }
}
# Terraform providers are large: keep them out of the repository and of OneDrive
$env:TF_PLUGIN_CACHE_DIR = Join-Path $SR_HOME 'tfcache'
New-Item -ItemType Directory -Force $env:TF_PLUGIN_CACHE_DIR | Out-Null

$global:SR_REPO = Split-Path $PSScriptRoot -Parent
$global:SR_WORKSPACE = Split-Path $SR_REPO -Parent
$global:SR_FRONTEND = Join-Path $SR_WORKSPACE 'SmartRecruit-frontend'
foreach ($name in 'SmartRecruit-Stitch-Angular', 'SmartRecruit-frontend') {
  if (Test-Path (Join-Path $SR_WORKSPACE "$name\angular.json")) { $global:SR_FRONTEND = Join-Path $SR_WORKSPACE $name; break }
}
