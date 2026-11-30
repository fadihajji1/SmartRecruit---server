<#
.SYNOPSIS
  Runs Terraform for one SmartRecruit stack with the right folder, data directory and remote state.
.EXAMPLE
  .\scripts\tf.ps1 bootstrap init        .\scripts\tf.ps1 bootstrap apply
  .\scripts\tf.ps1 lab init              (adds -backend-config=bucket=smartrecruit-tfstate-<account>)
  .\scripts\tf.ps1 lab plan                    review what will change
  .\scripts\tf.ps1 lab apply -auto-approve     then apply it (no interactive prompt)
  .\scripts\tf.ps1 lab output app_url
  .\scripts\tf.ps1 lab-k8s apply
.NOTES
  Deliberately a "simple" script (no [Parameter()] attributes): Terraform flags such as -auto-approve or -input=false
  then arrive in $args instead of being rejected by PowerShell's parameter binder.
  For the lab stack, admin_cidrs is written to admin.auto.tfvars.json from your current public IP before each run
  (Windows PowerShell 5.1 mangles quotes passed to native programs, so no JSON on the command line).
#>
param([ValidateSet('bootstrap', 'lab', 'lab-k8s', 'local-k8s')][string]$Stack)
if (-not $Stack) { throw 'usage: tf.ps1 <bootstrap|lab|lab-k8s|local-k8s> <terraform arguments>' }
$tfArgs = @($args)
if ($tfArgs.Count -eq 0) { $tfArgs = @('plan') }
if ($Stack -eq 'local-k8s') {
  . "$PSScriptRoot\common.ps1"
  $env:TF_DATA_DIR = Join-Path $SR_HOME 'tfdata\local-k8s'
} else {
  . "$PSScriptRoot\aws-env.ps1" -Quiet
  # one data folder per AWS account: switching labs never mixes their states
  $env:TF_DATA_DIR = Join-Path $SR_HOME "tfdata\$SR_ACCOUNT\$Stack"
}
$repo = $SR_REPO
$dir = if ($Stack -eq 'bootstrap') { Join-Path $repo 'infra\terraform\bootstrap' } else { Join-Path $repo "infra\terraform\envs\$Stack" }
$initArgs = @()
if ($Stack -eq 'lab' -or $Stack -eq 'lab-k8s') {
  $initArgs = @('-reconfigure', "-backend-config=bucket=smartrecruit-tfstate-$SR_ACCOUNT")
}
if ($Stack -eq 'bootstrap') {
  # this small state is local, one file per account, with a copy in the state bucket (restored here on a new PC)
  $stateFile = Join-Path $SR_HOME "tfdata\$SR_ACCOUNT\bootstrap.tfstate"
  $stateUri = "s3://smartrecruit-tfstate-$SR_ACCOUNT/bootstrap/terraform.tfstate"
  New-Item -ItemType Directory -Force (Split-Path $stateFile) | Out-Null
  # a state left in the folder by an older version of this script: moved to the folder of the account it belongs to
  $legacy = Join-Path $dir 'terraform.tfstate'
  if (Test-Path $legacy) {
    $owner = [regex]::Match([IO.File]::ReadAllText($legacy), 'smartrecruit-tfstate-(\d{12})').Groups[1].Value
    if (-not $owner) { $owner = 'unknown' }
    $target = Join-Path $SR_HOME "tfdata\$owner\bootstrap.tfstate"
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    if (Test-Path $target) { $target = "$target.legacy-$(Get-Date -Format yyyyMMddHHmmss)" }
    Move-Item $legacy $target
    Write-Host "bootstrap state moved to $target" -ForegroundColor DarkGray
  }
  if (-not (Test-Path $stateFile)) {
    $answer = (& aws s3api head-object --bucket "smartrecruit-tfstate-$SR_ACCOUNT" --key 'bootstrap/terraform.tfstate' 2>&1 | Out-String)
    if ($LASTEXITCODE -eq 0) {
      & aws s3 cp $stateUri $stateFile --only-show-errors
      if ($LASTEXITCODE -ne 0) { throw 'could not restore the bootstrap state from S3' }
    } elseif ($answer -notmatch '404|Not Found|NoSuchBucket') { throw "cannot check the bootstrap state in S3: $answer" }
  }
  $initArgs = @('-reconfigure', "-backend-config=path=$($stateFile.Replace('\', '/'))")
}
$extra = @()
if ($tfArgs[0] -eq 'init') { $extra = $initArgs }
elseif ($tfArgs[0] -notin 'fmt', 'version' -and -not (Test-Path (Join-Path $env:TF_DATA_DIR 'providers'))) {
  Write-Host "terraform init ($Stack)" -ForegroundColor DarkGray
  & terraform "-chdir=$dir" init -input=false @initArgs | Out-Host
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
if ($Stack -eq 'lab' -and $tfArgs[0] -ne 'init' -and $tfArgs[0] -ne 'output') {
  $ip = (Invoke-RestMethod -Uri 'https://checkip.amazonaws.com' -TimeoutSec 15).Trim()
  $json = '{ "admin_cidrs": ["' + $ip + '/32"] }'
  [IO.File]::WriteAllText((Join-Path $dir 'admin.auto.tfvars.json'), $json, (New-Object Text.UTF8Encoding $false))
  Write-Host "admin_cidrs = $ip/32" -ForegroundColor DarkGray
}
& terraform "-chdir=$dir" @tfArgs @extra
$code = $LASTEXITCODE
if ($Stack -eq 'bootstrap' -and $tfArgs[0] -eq 'apply' -and (Test-Path $stateFile)) {
  & aws s3 cp $stateFile $stateUri --only-show-errors
}
exit $code
