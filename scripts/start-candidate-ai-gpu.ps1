$ErrorActionPreference = 'Stop'

$sourceName = 'smartrecruit-candidate-ai-service'
$gpuName = 'smartrecruit-candidate-ai-gpu'
$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$envFile = Join-Path $repoRoot '.env'
$gpuContainerPort = 18093
$gpuScorerPort = 8000

$existing = docker inspect $sourceName | ConvertFrom-Json
$source = $existing[0]
$network = $source.NetworkSettings.Networks.PSObject.Properties.Name | Select-Object -First 1
if (-not $network) { throw 'The candidate AI container has no Docker network.' }

$wslHostIp = Get-NetIPAddress -InterfaceAlias 'vEthernet (WSL (Hyper-V firewall))' -AddressFamily IPv4 -ErrorAction Stop |
    Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 -ExpandProperty IPAddress
if (-not $wslHostIp) { throw 'Could not find the Windows WSL host interface.' }
$gpuScorerUrl = "http://$wslHostIp`:$gpuScorerPort"

$envLines = @(Get-Content -LiteralPath $envFile)
$urlPattern = '^\s*CV_ML_SERVICE_URL\s*='
$urlLine = "CV_ML_SERVICE_URL=$gpuScorerUrl"
$foundUrl = $false
for ($index = 0; $index -lt $envLines.Count; $index++) {
    if ($envLines[$index] -match $urlPattern) { $envLines[$index] = $urlLine; $foundUrl = $true }
}
if (-not $foundUrl) { $envLines += $urlLine }
Set-Content -LiteralPath $envFile -Value $envLines -Encoding utf8

$runArgs = @('run','-d','--name',$gpuName,'--network',$network,'--publish',"127.0.0.1:${gpuContainerPort}:8080",'--restart','unless-stopped')
foreach ($entry in $source.Config.Env) {
    if ($entry -like 'CV_ML_SERVICE_URL=*') { $entry = "CV_ML_SERVICE_URL=$gpuScorerUrl" }
    $runArgs += @('--env',$entry)
}
$runArgs += $source.Image

& docker @runArgs | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not start the GPU-routed candidate AI container.' }
Write-Output "GPU-routed candidate AI started on port $gpuContainerPort; its CV-ML URL is $gpuScorerUrl."
