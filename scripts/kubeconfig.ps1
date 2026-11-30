<#
.SYNOPSIS
  Copies the k3s kubeconfig from the AWS server to ~/.kube/smartrecruit-lab.yaml (API on the Elastic IP, port 6443).
  Then:  $env:KUBECONFIG = "$HOME\.kube\smartrecruit-lab.yaml";  kubectl get nodes
#>
param(
  [string]$KeyPath,
  [string]$Out = "$HOME\.kube\smartrecruit-lab.yaml"
)
. "$PSScriptRoot\aws-env.ps1" -Quiet
if (-not $KeyPath) { $KeyPath = $SR_SSH_KEY }
$ip = (& aws ec2 describe-instances --filters "Name=tag:Project,Values=smartrecruit" "Name=tag:Role,Values=k3s-server" "Name=instance-state-name,Values=running" --query "Reservations[0].Instances[0].PublicIpAddress" --output text | Out-String).Trim()
if (-not $ip -or $ip -eq 'None') { throw 'The SmartRecruit server is not running. Start the lab, then run scripts\lab-start.ps1.' }
if (-not (Test-Path $KeyPath)) { throw "SSH key not found: $KeyPath (written by 'tf.ps1 lab apply')" }
# Windows OpenSSH refuses a private key that other accounts can read
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
& icacls $KeyPath /inheritance:r /grant:r "*${sid}:(F)" | Out-Null
$lines = & ssh -i $KeyPath -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 "ubuntu@$ip" 'sudo cat /etc/rancher/k3s/k3s.yaml'
if ($LASTEXITCODE -ne 0) { throw "ssh to $ip failed. If your public IP changed, run: .\scripts\tf.ps1 lab apply (updates admin_cidrs)" }
$yaml = ($lines -join "`n").Replace('https://127.0.0.1:6443', "https://$($ip):6443").Replace(': default', ': smartrecruit-lab')
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
# no BOM, no UTF-16: kubectl and Terraform read it as plain UTF-8
[IO.File]::WriteAllText($Out, $yaml + "`n", (New-Object Text.UTF8Encoding $false))
Write-Host "kubeconfig written to $Out"
Write-Host "  `$env:KUBECONFIG = '$Out'; kubectl get nodes -o wide"
