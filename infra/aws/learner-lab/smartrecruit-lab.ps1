<#
  SmartRecruit on an AWS Academy Learner Lab: one t3.large server running k3s (us-east-1).

  Start the lab first (AWS Details > AWS CLI > copy the three lines into aws-key.txt next to the project folders), then:
    .\smartrecruit-lab.ps1              everything: AWS resources, images, release (first time: 30 to 45 minutes)
    .\smartrecruit-lab.ps1 -Step infra    registries, bucket, firewall, fixed IP, server
    .\smartrecruit-lab.ps1 -Step release  build and push the 9 images (needs Docker or Kiri) and publish them;
                                          the server deploys the new release within 2 minutes
    .\smartrecruit-lab.ps1 -Step status   address, server state, administrator password

  The keys are read from aws-key.txt for this run only; nothing is written to your AWS settings or to Git.
  Learner Lab sessions end after a few hours: the server stops and starts again with the lab, data included.
#>
param(
  [ValidateSet('all', 'infra', 'release', 'status')] [string]$Step = 'all',
  [string]$KeyFile,
  [string]$InstanceType = 't3.large',
  [string]$Region = 'us-east-1'
)
$ErrorActionPreference = 'Continue'
$Backend = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$Workspace = Split-Path $Backend
$Frontend = Join-Path $Workspace 'SmartRecruit-Stitch-Angular'
if (-not $KeyFile) { $KeyFile = Join-Path $Workspace 'aws-key.txt' }
$env:Path = "$env:LOCALAPPDATA\Kiri\bin;$env:Path"
$Services = 'identity-service', 'recruitment-service', 'candidate-ai-service', 'subscription-service', 'interview-service',
            'notification-service', 'analytics-service', 'api-gateway'
$Tmp = Join-Path $env:TEMP 'smartrecruit-lab'; New-Item -ItemType Directory -Force $Tmp | Out-Null

function Say($text) { Write-Host "`n== $text" -ForegroundColor Cyan }
function Fail($text) { Write-Host "`n$text" -ForegroundColor Red; exit 1 }
function Aws {
  $out = & aws @args --region $Region --output json
  if ($LASTEXITCODE -ne 0) { Fail "AWS command failed: aws $($args -join ' ')" }
  if ($out) { ($out | Out-String) | ConvertFrom-Json }
}
function AwsQuiet { & aws @args --region $Region --output json *> $null; return $LASTEXITCODE }
function S3Copy($from, $to) { & aws s3 cp $from $to --region $Region --only-show-errors; if ($LASTEXITCODE -ne 0) { Fail "Upload failed: $to" } }
function WriteLf($path, $text) { [IO.File]::WriteAllText($path, ($text -replace "`r`n", "`n"), (New-Object Text.UTF8Encoding $false)) }

# ---------------------------------------------------------------- sign in with the Learner Lab keys
if (-not (Get-Command aws -ErrorAction SilentlyContinue)) { Fail 'AWS CLI not found. Install it from https://awscli.amazonaws.com/AWSCLIV2.msi and open a new window.' }
if (-not (Test-Path $KeyFile)) { Fail "Key file not found: $KeyFile" }
$raw = Get-Content -Raw $KeyFile
foreach ($name in 'aws_access_key_id', 'aws_secret_access_key', 'aws_session_token') {
  if ($raw -match "(?m)^\s*$name\s*=\s*(\S+)") { Set-Item "env:$($name.ToUpper())" $Matches[1] } else { Fail "$name is missing in $KeyFile" }
}
Remove-Item env:AWS_PROFILE -ErrorAction SilentlyContinue
$Account = (Aws sts get-caller-identity).Account
if (-not $Account) { Fail 'The keys were refused. Start the lab again and copy fresh keys into aws-key.txt.' }
$Bucket = "smartrecruit-deploy-$Account"
$Registry = "$Account.dkr.ecr.$Region.amazonaws.com"
Write-Host "AWS account $Account, region $Region"

function Find-Server {
  (Aws ec2 describe-instances --filters Name=tag:Project,Values=smartrecruit Name=instance-state-name,Values=pending,running,stopping,stopped).Reservations |
    ForEach-Object { $_.Instances } | Select-Object -First 1
}
function Find-Address { (Aws ec2 describe-addresses --filters Name=tag:Project,Values=smartrecruit).Addresses | Select-Object -First 1 }

function Step-Infra {
  Say 'Image registries'
  $have = @((Aws ecr describe-repositories).repositories | ForEach-Object { $_.repositoryName })
  foreach ($s in $Services + 'frontend') {
    if ($have -notcontains "smartrecruit/$s") { Aws ecr create-repository --repository-name "smartrecruit/$s" --image-scanning-configuration scanOnPush=true | Out-Null; Write-Host "  created smartrecruit/$s" }
  }

  Say 'Release bucket'
  if ((AwsQuiet s3api head-bucket --bucket $Bucket) -ne 0) { Aws s3api create-bucket --bucket $Bucket | Out-Null; Write-Host "  created $Bucket" }

  Say 'Firewall (ports 80 and 443 only)'
  $vpc = (Aws ec2 describe-vpcs --filters Name=isDefault,Values=true).Vpcs[0].VpcId
  $sg = (Aws ec2 describe-security-groups --filters Name=group-name,Values=smartrecruit-web "Name=vpc-id,Values=$vpc").SecurityGroups | Select-Object -First 1
  if ($sg) { $sgId = $sg.GroupId } else {
    $sgId = (Aws ec2 create-security-group --group-name smartrecruit-web --description 'SmartRecruit web: HTTP and HTTPS' --vpc-id $vpc).GroupId
    foreach ($port in 80, 443) { Aws ec2 authorize-security-group-ingress --group-id $sgId --protocol tcp --port $port --cidr 0.0.0.0/0 | Out-Null }
  }

  Say 'Fixed public address'
  $addr = Find-Address
  if (-not $addr) {
    $addr = Aws ec2 allocate-address --domain vpc --tag-specifications 'ResourceType=elastic-ip,Tags=[{Key=Project,Value=smartrecruit},{Key=Name,Value=smartrecruit-ip}]'
  }
  Write-Host "  $($addr.PublicIp)"

  Say 'Server'
  $server = Find-Server
  if (-not $server) {
    $ami = (Aws ssm get-parameter --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id).Parameter.Value
    $userData = Join-Path $Tmp 'user-data.sh'
    $bootstrap = Get-Content -Raw (Join-Path $Backend 'infra\aws\bootstrap.sh')
    WriteLf $userData ("#!/bin/bash`nOVERLAY=aws-lab`n" + ($bootstrap -replace '^#!/bin/bash\r?\n', ''))
    $disk = Join-Path $Tmp 'disk.json'
    WriteLf $disk '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":60,"VolumeType":"gp3","DeleteOnTermination":true}}]'
    $server = (Aws ec2 run-instances --image-id $ami --instance-type $InstanceType --count 1 `
      --iam-instance-profile Name=LabInstanceProfile --security-group-ids $sgId `
      --user-data "file://$userData" --block-device-mappings "file://$disk" `
      --metadata-options 'HttpTokens=required,HttpEndpoint=enabled' `
      --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=smartrecruit-k3s},{Key=Project,Value=smartrecruit}]').Instances[0]
    Write-Host "  launched $($server.InstanceId) ($InstanceType)"
  }
  if ($server.State.Name -eq 'stopped') { Aws ec2 start-instances --instance-ids $server.InstanceId | Out-Null; Write-Host '  starting the stopped server' }
  & aws ec2 wait instance-running --instance-ids $server.InstanceId --region $Region
  if ($addr.InstanceId -ne $server.InstanceId) {
    Aws ec2 associate-address --allocation-id $addr.AllocationId --instance-id $server.InstanceId | Out-Null
  }
  Write-Host "  $($server.InstanceId) running at $($addr.PublicIp). It installs k3s by itself (about 5 minutes)."
}

function New-Tag {
  $sha = (& git -C $Backend rev-parse --short HEAD 2>$null)
  if (-not $sha) { $sha = 'local' }
  "$sha-$(Get-Date -Format yyyyMMddHHmm)"
}

function Step-Images($tag) {
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Fail 'docker not found. Start Kiri (or Docker) and try again.' }
  Say "Signing in to the registry $Registry"
  (& aws ecr get-login-password --region $Region) | & docker login --username AWS --password-stdin $Registry
  if ($LASTEXITCODE -ne 0) { Fail 'docker login failed.' }
  foreach ($s in $Services) {
    Say "Building $s ($tag)"
    & docker build -t "$Registry/smartrecruit/${s}:$tag" --build-arg "MODULE=services/$s" --build-arg "APP_JAR=$s" $Backend
    if ($LASTEXITCODE -ne 0) { Fail "Build failed for $s." }
    & docker push "$Registry/smartrecruit/${s}:$tag"; if ($LASTEXITCODE -ne 0) { Fail "Push failed for $s." }
  }
  Say "Building the web app ($tag)"
  & docker build -t "$Registry/smartrecruit/frontend:$tag" $Frontend
  if ($LASTEXITCODE -ne 0) { Fail 'Build failed for the web app.' }
  & docker push "$Registry/smartrecruit/frontend:$tag"; if ($LASTEXITCODE -ne 0) { Fail 'Push failed for the web app.' }
}

function Step-Release($tag) {
  Say "Publishing release $tag"
  $bundle = Join-Path $Tmp 'release.tgz'
  & tar -czf $bundle -C $Backend kubernetes infra/aws/deploy.sh
  if ($LASTEXITCODE -ne 0) { Fail 'Could not package the manifests.' }
  S3Copy $bundle "s3://$Bucket/bundles/$tag.tgz"
  S3Copy (Join-Path $Backend 'infra\aws\deploy.sh') "s3://$Bucket/deploy.sh"
  foreach ($what in 'backend', 'frontend') {
    $f = Join-Path $Tmp $what; WriteLf $f $tag
    S3Copy $f "s3://$Bucket/release/$what"
  }
  Write-Host '  The server picks it up within 2 minutes, then the services start (5 to 10 minutes the first time).'
}

function Step-Status {
  Say 'Status'
  $server = Find-Server; $addr = Find-Address
  if (-not $server) { Write-Host '  No SmartRecruit server yet: run with -Step infra.'; return }
  $hostName = "$($addr.PublicIp -replace '\.', '-').sslip.io"
  Write-Host "  Server   : $($server.InstanceId), $($server.State.Name)"
  Write-Host "  Web app  : https://$hostName"
  $pw = & aws ssm get-parameter --name /smartrecruit/admin-password --with-decryption --query Parameter.Value --output text --region $Region 2>$null
  if ($LASTEXITCODE -eq 0) { Write-Host "  Admin    : admin@smartrecruit.tn / $pw" } else { Write-Host '  Admin    : password not created yet (the server is still installing).' }
  try { $r = Invoke-WebRequest "http://$hostName/" -UseBasicParsing -TimeoutSec 10; Write-Host "  Site     : answering (HTTP $($r.StatusCode))" }
  catch { Write-Host '  Site     : not answering yet. The first start takes 10 to 15 minutes after the release.' }
}

switch ($Step) {
  'infra'   { Step-Infra; Step-Status }
  'release' { $t = New-Tag; Step-Images $t; Step-Release $t; Step-Status }
  'status'  { Step-Status }
  'all'     { Step-Infra; $t = New-Tag; Step-Images $t; Step-Release $t; Step-Status }
}
