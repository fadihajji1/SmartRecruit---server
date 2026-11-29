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
  $env:Path = "D:\5emeGL\DevOps\tools;$env:Path"
  $repo = Split-Path $PSScriptRoot -Parent
} else {
  . "$PSScriptRoot\aws-env.ps1" -Quiet
  $repo = $SR_REPO
}
$dir = if ($Stack -eq 'bootstrap') { Join-Path $repo 'infra\terraform\bootstrap' } else { Join-Path $repo "infra\terraform\envs\$Stack" }
$env:TF_DATA_DIR = "D:\5emeGL\tfdata\$Stack"
$extra = @()
if ($tfArgs[0] -eq 'init' -and ($Stack -eq 'lab' -or $Stack -eq 'lab-k8s')) {
  $extra += "-backend-config=bucket=smartrecruit-tfstate-$SR_ACCOUNT"
}
if ($Stack -eq 'lab' -and $tfArgs[0] -ne 'init' -and $tfArgs[0] -ne 'output') {
  $ip = (Invoke-RestMethod -Uri 'https://checkip.amazonaws.com' -TimeoutSec 15).Trim()
  $json = '{ "admin_cidrs": ["' + $ip + '/32"] }'
  [IO.File]::WriteAllText((Join-Path $dir 'admin.auto.tfvars.json'), $json, (New-Object Text.UTF8Encoding $false))
  Write-Host "admin_cidrs = $ip/32" -ForegroundColor DarkGray
}
& terraform "-chdir=$dir" @tfArgs @extra
exit $LASTEXITCODE
