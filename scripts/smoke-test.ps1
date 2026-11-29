<#
.SYNOPSIS
  End-to-end checks of the AWS deployment from outside the cluster. Exit code = number of failed checks.
#>
param([string]$HostName)
. "$PSScriptRoot\aws-env.ps1" -Quiet
if (-not $HostName) {
  $ip = (& aws ec2 describe-instances --filters "Name=tag:Project,Values=smartrecruit" "Name=tag:Role,Values=k3s-server" "Name=instance-state-name,Values=running" --query "Reservations[0].Instances[0].PublicIpAddress" --output text | Out-String).Trim()
  if (-not $ip -or $ip -eq 'None') { throw 'server not running' }
  $HostName = ($ip -replace '\.', '-') + '.sslip.io'
}
$base = "https://$HostName"
$failures = 0
function Check($name, [scriptblock]$test) {
  try { $detail = & $test; Write-Host "[ OK ] $name $detail" -ForegroundColor Green }
  catch { $script:failures++; Write-Host "[FAIL] $name - $($_.Exception.Message)" -ForegroundColor Red }
}
function Status-Of($uri, $headers = @{}) {
  try { (Invoke-WebRequest -Uri $uri -Headers $headers -UseBasicParsing -TimeoutSec 20 -MaximumRedirection 0 -ErrorAction SilentlyContinue).StatusCode }
  catch { if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { throw } }
}
$ssmPrefix = '/smartrecruit/lab'
function Get-Secret($name) { (& aws ssm get-parameter --name "$ssmPrefix/$name" --with-decryption --query Parameter.Value --output text | Out-String).Trim() }

Check 'TLS certificate from Let''s Encrypt (not staging)' {
  $tcp = New-Object Net.Sockets.TcpClient($HostName, 443)
  $ssl = New-Object Net.Security.SslStream($tcp.GetStream(), $false, ({ $true }))
  $ssl.AuthenticateAsClient($HostName)
  $cert = New-Object Security.Cryptography.X509Certificates.X509Certificate2 $ssl.RemoteCertificate
  $tcp.Close()
  if ($cert.Issuer -notmatch "Let's Encrypt" -or $cert.Issuer -match 'STAGING') { throw "issuer is $($cert.Issuer)" }
  "($($cert.Issuer), valid until $($cert.NotAfter.ToString('yyyy-MM-dd')))"
}
Check 'HTTP redirects to HTTPS' {
  $code = Status-Of "http://$HostName/"
  if ($code -ne 301 -and $code -ne 308) { throw "HTTP returned $code" }
}
Check 'web app' { $code = Status-Of "$base/"; if ($code -ne 200) { throw "status $code" } }
Check 'public API: plans' { $r = Invoke-RestMethod "$base/api/v1/subscriptions/plans" -TimeoutSec 20; "($(@($r).Count) plans)" }
Check 'public API: jobs' { Invoke-RestMethod "$base/api/v1/jobs" -TimeoutSec 20 | Out-Null }
Check 'admin sign-in' {
  $body = @{ email = 'admin@smartrecruit.tn'; password = (Get-Secret 'admin-password') } | ConvertTo-Json
  $r = Invoke-RestMethod -Method Post -Uri "$base/api/v1/auth/login" -ContentType 'application/json' -Body $body -TimeoutSec 20
  if (-not $r.accessToken) { throw 'no accessToken in the response' }
}
Check 'interview-room WebSocket route reaches the service' {
  # without a token interview-service refuses the handshake. The gateway may already have answered 101 to the client, and
  # then closes at once; what must never happen is a connection that stays open or a room 'welcome' message.
  $out = Join-Path $env:TEMP 'smartrecruit-ws.bin'
  $res = (& curl.exe -s --http1.1 -m 10 -o $out -w '%{http_code} %{time_total}' -H 'Connection: Upgrade' -H 'Upgrade: websocket' -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' "$base/ws/interviews/00000000-0000-0000-0000-000000000000" | Out-String).Trim()
  $curlExit = $LASTEXITCODE
  $code = ($res -split ' ')[0]
  if ($code -notin @('101', '400', '401', '403')) { throw "status $code" }
  if ($code -eq '101') {
    if ($curlExit -eq 28) { throw 'connection stayed open without a token' }
    $bytes = [IO.File]::ReadAllBytes($out)
    if ($bytes.Length -lt 1 -or $bytes[0] -ne 0x88) { throw 'expected an immediate WebSocket close frame' }
  }
  "(refused without a token: $code)"
}
Check 'Kibana refuses anonymous access' {
  $code = Status-Of "https://kibana.$HostName/api/status"
  if ($code -ne 401) { throw "status $code" }
}
Check 'Kibana accepts the admin password' {
  $pair = 'admin:' + (Get-Secret 'kibana-password')
  $auth = @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($pair)) }
  $code = Status-Of "https://kibana.$HostName/api/status" $auth
  if ($code -ne 200) { throw "status $code" }
}
Write-Host "`n$failures failed check(s) on $base"
exit $failures
