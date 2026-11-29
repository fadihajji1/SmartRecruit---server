<#
.SYNOPSIS
  After starting the Learner Lab: makes sure both nodes run, then waits until the site answers.
#>
. "$PSScriptRoot\aws-env.ps1"
$ids = (& aws ec2 describe-instances --filters "Name=tag:Project,Values=smartrecruit" "Name=instance-state-name,Values=stopped,stopping,pending,running" --query "Reservations[].Instances[].InstanceId" --output text | Out-String).Trim() -split '\s+'
if (-not $ids -or -not $ids[0]) { throw 'No SmartRecruit nodes found: run .\scripts\tf.ps1 lab apply first' }
& aws ec2 start-instances --instance-ids @ids | Out-Null
& aws ec2 wait instance-running --instance-ids @ids
$hostName = ((& "$PSScriptRoot\tf.ps1" lab output -raw host) | Out-String).Trim()
Write-Host "nodes running; waiting for https://$hostName (pods need 3 to 6 minutes after a restart)"
$deadline = (Get-Date).AddMinutes(15)
while ((Get-Date) -lt $deadline) {
  try { if ((Invoke-WebRequest "https://$hostName/api/v1/subscriptions/plans" -UseBasicParsing -TimeoutSec 10).StatusCode -eq 200) { Write-Host 'SmartRecruit is up' -ForegroundColor Green; exit 0 } } catch { }
  Start-Sleep -Seconds 20
}
Write-Host 'Still not answering after 15 minutes: run .\scripts\kubeconfig.ps1 then .\scripts\check-cluster.ps1' -ForegroundColor Yellow
exit 1
