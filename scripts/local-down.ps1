<#
.SYNOPSIS
  Deletes the local kind cluster and its Terraform state (the AWS environment is not touched).
#>
$env:Path = "D:\5emeGL\DevOps\tools;$env:LOCALAPPDATA\Kiri\bin;$env:Path"
$repo = Split-Path $PSScriptRoot -Parent
& kind delete cluster --name smartrecruit
Remove-Item (Join-Path $repo 'infra\terraform\envs\local-k8s\terraform.tfstate*') -ErrorAction SilentlyContinue
Remove-Item 'D:\5emeGL\tfdata\local-k8s' -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'local cluster removed'
