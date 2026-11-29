<#
.SYNOPSIS
  Diagnostic dashboard in the spirit of Lab 2's 05-check.sh, for the SmartRecruit cluster (AWS or kind).
.EXAMPLE
  .\scripts\check-cluster.ps1                       uses $env:KUBECONFIG (AWS: ~/.kube/smartrecruit-lab.yaml)
  .\scripts\check-cluster.ps1 -Context kind-smartrecruit
#>
param([string]$Context)
$env:Path = "D:\5emeGL\DevOps\tools;$env:Path"
$ctx = @()
if ($Context) { $ctx = @('--context', $Context) }
function Section($title) { Write-Host "`n== $title" -ForegroundColor Cyan }
Section '1. Cluster and nodes';      & kubectl @ctx get nodes -o wide --show-labels
Section '2. Namespaces';             & kubectl @ctx get ns smartrecruit logging
foreach ($ns in 'smartrecruit', 'logging') {
  Section "3. Pods in $ns";          & kubectl @ctx -n $ns get pods -o wide
  $bad = & kubectl @ctx -n $ns get pods --no-headers 2>$null | Where-Object { $_ -notmatch '\s(Running|Completed)\s' -or $_ -match '\s0/' }
  if ($bad) { Write-Host 'Not ready:' -ForegroundColor Yellow; $bad }
}
Section '4. Services';               & kubectl @ctx -n smartrecruit get svc; & kubectl @ctx -n logging get svc
Section '5. Ingress (hosts, address)'; & kubectl @ctx get ingress -A
Section '6. Certificates';           & kubectl @ctx get certificate -A 2>$null
Section '7. Helm releases';          & helm list -A
Section '8. Resource use';           & kubectl @ctx top nodes 2>$null; & kubectl @ctx -n smartrecruit top pods 2>$null
Section '9. Recent warnings';        & kubectl @ctx get events -A --field-selector type=Warning --sort-by=.lastTimestamp 2>$null | Select-Object -Last 15
Section '10. DNS and HTTP'
$hostName = (& kubectl @ctx -n smartrecruit get ingress smartrecruit -o jsonpath='{.spec.rules[0].host}' | Out-String).Trim()
if ($hostName) {
  try { $addr = (Resolve-DnsName $hostName -Type A -ErrorAction Stop | Select-Object -First 1).IPAddress; Write-Host "$hostName -> $addr" }
  catch { Write-Host "$hostName does not resolve" -ForegroundColor Red }
}
