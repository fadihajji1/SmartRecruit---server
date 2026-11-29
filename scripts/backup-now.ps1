<#
.SYNOPSIS
  Runs the nightly PostgreSQL backup now and lists the backups in S3.
#>
. "$PSScriptRoot\aws-env.ps1" -Quiet
if (-not $env:KUBECONFIG) { $env:KUBECONFIG = "$HOME\.kube\smartrecruit-lab.yaml" }
$job = "postgres-backup-manual-$(Get-Date -Format 'yyyyMMddHHmmss')"
& kubectl -n smartrecruit create job $job --from=cronjob/postgres-backup
& kubectl -n smartrecruit wait --for=condition=complete "job/$job" --timeout=15m
& kubectl -n smartrecruit logs "job/$job" -c upload
& aws s3 ls "s3://$SR_BUCKET/backups/postgres/" --recursive | Select-Object -Last 10
