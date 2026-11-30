<#
.SYNOPSIS
  Deletes the local kind cluster and its Terraform state (the AWS environment is not touched).
#>
. "$PSScriptRoot\common.ps1"
$repo = Split-Path $PSScriptRoot -Parent
& kind delete cluster --name smartrecruit
Remove-Item (Join-Path $repo 'infra\terraform\envs\local-k8s\terraform.tfstate*') -ErrorAction SilentlyContinue
Remove-Item (Join-Path $SR_HOME 'tfdata\local-k8s') -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'local cluster removed'
