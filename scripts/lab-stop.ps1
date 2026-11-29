<#
.SYNOPSIS
  Stops both nodes to save Learner Lab credit (disks, data and the Elastic IP are kept).
#>
. "$PSScriptRoot\aws-env.ps1"
$ids = (& aws ec2 describe-instances --filters "Name=tag:Project,Values=smartrecruit" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text | Out-String).Trim() -split '\s+'
if (-not $ids -or -not $ids[0]) { Write-Host 'nothing running'; exit 0 }
& aws ec2 stop-instances --instance-ids @ids | Out-Null
Write-Host "stopping $($ids -join ', ')"
