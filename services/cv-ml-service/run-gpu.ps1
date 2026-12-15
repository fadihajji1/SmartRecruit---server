$ErrorActionPreference = 'Stop'

$serviceRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent (Split-Path -Parent $serviceRoot)
$envFile = Join-Path $repoRoot '.env'
$keyLine = Get-Content -LiteralPath $envFile | Where-Object { $_ -match '^\s*CV_ML_API_KEY\s*=' } | Select-Object -Last 1
if (-not $keyLine) { throw 'CV_ML_API_KEY is missing from the repository .env file.' }
$apiKey = ($keyLine -replace '^\s*CV_ML_API_KEY\s*=\s*', '').Trim()
if ($apiKey.Length -ge 2 -and $apiKey[0] -in @('"', "'") -and $apiKey[-1] -eq $apiKey[0]) {
    $apiKey = $apiKey.Substring(1, $apiKey.Length - 2)
}

$env:CV_ML_API_KEY = $apiKey
$env:CV_ML_DEVICE = 'gpu'
$env:CV_ML_LOCAL_MODEL_ONLY = 'true'
$env:FASTEMBED_CACHE_PATH = Join-Path $serviceRoot 'models\fastembed_cache'
$env:DEV_MODE = 'false'
$env:CV_SLM_ENABLED = 'false'
$env:CV_LLM_ENABLED = 'false'
Set-Location -LiteralPath $serviceRoot
& (Join-Path $serviceRoot '.venv-gpu\Scripts\python.exe') -m uvicorn app.main:app --host 0.0.0.0 --port 8000
