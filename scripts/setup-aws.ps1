<#
.SYNOPSIS
  Deploys SmartRecruit to an AWS Academy Learner Lab from a fresh PC (started by deploy-aws.bat).
  Tools, keys, Terraform, k3s cluster, images, release, smoke test. Safe to run again: at each new lab session it
  starts the nodes, updates the allowed IP and deploys only if the code changed.
.PARAMETER Build
  docker = images built on this PC (Docker must run); github = built by GitHub Actions (the repositories' AWS secrets
  are then replaced by this lab's keys); auto = docker if it is running, otherwise github.
.PARAMETER CheckOnly
  Stops after checking the tools, the keys and the account. Creates nothing on AWS.
#>
param(
  [ValidateSet('auto', 'docker', 'github')][string]$Build = 'auto',
  [switch]$CheckOnly,
  [switch]$SkipDemo,
  [switch]$Yes
)
$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
$BackendRepo = 'MortadhaBoufaied/SmartRecruit-backend'
$FrontendRepo = 'MortadhaBoufaied/SmartRecruit-frontend'
$Branch = 'production-ready'
$TerraformVersion = '1.9.8'; $HelmVersion = 'v3.16.4'; $KubectlVersion = 'v1.37.3'

function Step($text) { Write-Host "`n=== $text" -ForegroundColor Cyan }
function Ask($question) {
  if ($Yes) { return $true }
  return ((Read-Host "$question [y/N]") -match '^\s*(y|yes|o|oui)\s*$')
}
function Need($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" } }
function Update-Path {
  $known = $env:Path -split ';'
  foreach ($scope in 'Machine', 'User') {
    foreach ($p in ([Environment]::GetEnvironmentVariable('Path', $scope) -split ';')) {
      if ($p -and $known -notcontains $p) { $env:Path += ";$p"; $known += $p }
    }
  }
}
function Test-Tool($name) { [bool](Get-Command $name -CommandType Application -ErrorAction SilentlyContinue) }
function Install-Winget($name, $id) {
  if (Test-Tool $name) { return }
  if (-not (Test-Tool 'winget')) { throw "$name is missing and winget is not available: install $id by hand, then run this again" }
  Write-Host "installing $id (Windows may ask for permission)"
  & winget install --id $id -e --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
  Update-Path
  if (-not (Test-Tool $name)) { throw "$name is still not found: close this window, open a new one and run deploy-aws.bat again" }
}
# downloads one file and checks its published SHA-256 before it is used
function Get-Verified($url, $file, $sumUrl, $pattern) {
  & curl.exe -fsSL --retry 3 -o $file $url; Need "download of $url"
  $sums = (& curl.exe -fsSL --retry 3 $sumUrl | Out-String); Need "download of $sumUrl"
  $match = [regex]::Match($sums, $pattern)
  if (-not $match.Success) { throw "no checksum found in $sumUrl" }
  if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $match.Groups[1].Value) {
    Remove-Item $file -Force
    throw "checksum mismatch for $url"
  }
}
function Install-Zip($name, $url, $sumUrl, $pattern, $inner) {
  if (Test-Tool $name) { return }
  Write-Host "downloading $name"
  $work = Join-Path ([IO.Path]::GetTempPath()) ('sr-' + [guid]::NewGuid())
  New-Item -ItemType Directory -Force $work | Out-Null
  try {
    Get-Verified $url "$work\tool.zip" $sumUrl $pattern
    Expand-Archive "$work\tool.zip" "$work\x" -Force
    Copy-Item (Join-Path "$work\x" $inner) (Join-Path $SR_TOOLS "$name.exe") -Force
  } finally { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
}

function Install-Tools {
  New-Item -ItemType Directory -Force $SR_TOOLS | Out-Null
  if (($env:Path -split ';') -notcontains $SR_TOOLS) { $env:Path = "$SR_TOOLS;$env:Path" }
  Update-Path
  foreach ($t in 'ssh', 'curl.exe', 'tar') { if (-not (Test-Tool $t)) { throw "$t is missing: it is part of Windows 10/11 (Settings > Optional features > OpenSSH Client)" } }
  Install-Winget 'git' 'Git.Git'
  Install-Winget 'aws' 'Amazon.AWSCLI'
  $tf = "https://releases.hashicorp.com/terraform/$TerraformVersion"
  Install-Zip 'terraform' "$tf/terraform_${TerraformVersion}_windows_amd64.zip" "$tf/terraform_${TerraformVersion}_SHA256SUMS" "([0-9a-f]{64})\s+terraform_$([regex]::Escape($TerraformVersion))_windows_amd64\.zip" 'terraform.exe'
  $h = "https://get.helm.sh/helm-$HelmVersion-windows-amd64.zip"
  Install-Zip 'helm' $h "$h.sha256sum" '([0-9a-f]{64})' 'windows-amd64\helm.exe'
  if (-not (Test-Tool 'kubectl')) {
    Write-Host 'downloading kubectl'
    $k = "https://dl.k8s.io/release/$KubectlVersion/bin/windows/amd64/kubectl.exe"
    Get-Verified $k (Join-Path $SR_TOOLS 'kubectl.exe') "$k.sha256" '([0-9a-f]{64})'
  }
  foreach ($t in 'git', 'aws', 'terraform', 'helm', 'kubectl') { Write-Host ("  {0,-10} {1}" -f $t, (Get-Command $t -CommandType Application | Select-Object -First 1).Source) }
}

# The keys come from the clipboard: nothing is typed or shown on the screen, and long tokens are not cut.
function Read-Keys {
  $file = Join-Path $SR_WORKSPACE 'aws-key.txt'
  while ($true) {
    Write-Host "`nIn the Learner Lab: Start Lab, wait for the green light, AWS Details > AWS CLI > Show."
    Write-Host 'Select the whole block (the 3 aws_... lines), copy it (Ctrl+C), then come back here.'
    Read-Host 'Press Enter when it is copied' | Out-Null
    $text = [string](Get-Clipboard -Raw -ErrorAction SilentlyContinue)
    $lines = @('[default]')
    foreach ($name in 'aws_access_key_id', 'aws_secret_access_key', 'aws_session_token') {
      $m = [regex]::Match($text, "(?m)^\s*$name\s*=\s*(\S+)")
      if ($m.Success) { $lines += "$name=$($m.Groups[1].Value)" }
    }
    if ($lines.Count -ne 4) { Write-Host 'The clipboard does not contain the three keys. Try again (Ctrl+C here to stop).' -ForegroundColor Yellow; continue }
    [IO.File]::WriteAllText($file, (($lines -join "`r`n") + "`r`n"), (New-Object Text.UTF8Encoding $false))
    Set-Clipboard -Value ' ' -ErrorAction SilentlyContinue
    Write-Host "keys saved in $file (outside Git)"
    return
  }
}

# Returns '' when the keys work on a Learner Lab account, otherwise the reason.
function Test-Keys {
  try { . "$PSScriptRoot\aws-env.ps1" -Quiet } catch { return $_.Exception.Message.Split("`n")[0] }
  $arn = (& aws sts get-caller-identity --query Arn --output text | Out-String).Trim()
  if ($arn -notmatch ':assumed-role/voclabs/') { return 'these keys are not from a Learner Lab (role voclabs): refusing to create anything' }
  # keys of an ended session still answer sts, but every other call is denied
  $answer = (& aws ec2 describe-vpcs --max-items 1 --output text 2>&1 | Out-String)
  if ($LASTEXITCODE -ne 0) {
    if ($answer -match 'voc-cancel-cred') { return 'the lab session has ended: start the lab and copy the new keys' }
    return "AWS refused a simple call: $answer"
  }
  & aws iam get-instance-profile --instance-profile-name LabInstanceProfile --output text 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) { return 'LabInstanceProfile not found: this does not look like a Learner Lab account' }
  return ''
}

function Get-Keys {
  if (Test-Path (Join-Path $SR_WORKSPACE 'aws-key.txt')) {
    $reason = Test-Keys
    if (-not $reason) {
      if (Ask "The saved keys work (lab account $SR_ACCOUNT). Use them?") { return }
    } else { Write-Host "The saved keys cannot be used: $reason" -ForegroundColor Yellow }
  }
  while ($true) {
    Read-Keys
    $reason = Test-Keys
    if (-not $reason) { return }
    Remove-Item (Join-Path $SR_WORKSPACE 'aws-key.txt') -Force   # never keep keys that were refused
    Write-Host $reason -ForegroundColor Red
  }
}

function Invoke-Ssh($command) {
  & ssh -i $SR_SSH_KEY -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 -o BatchMode=yes "ubuntu@$($script:ServerIp)" $command
}

function Deploy-Infrastructure {
  $vars = Join-Path $SR_REPO 'infra\terraform\envs\lab\terraform.tfvars'
  if (-not (Test-Path $vars)) { Copy-Item "$vars.example" $vars }
  & "$PSScriptRoot\tf.ps1" bootstrap apply -auto-approve -input=false | Out-Host; Need 'terraform bootstrap'

  # a lab that was stopped: the nodes must run before anything else
  $ids = (& aws ec2 describe-instances --filters 'Name=tag:Project,Values=smartrecruit' 'Name=instance-state-name,Values=stopped,stopping' --query 'Reservations[].Instances[].InstanceId' --output text | Out-String).Trim()
  if ($ids) {
    $list = $ids -split '\s+'
    & aws ec2 wait instance-stopped --instance-ids @list
    & aws ec2 start-instances --instance-ids @list | Out-Null; Need 'starting the nodes'
    & aws ec2 wait instance-running --instance-ids @list; Need 'waiting for the nodes'
  }

  $plan = "$SR_HOME\tfdata\$SR_ACCOUNT\lab.tfplan".Replace('\', '/')
  try {
    $text = (& "$PSScriptRoot\tf.ps1" lab plan -input=false -no-color "-out=$plan" | Out-String)
    if ($LASTEXITCODE -ne 0) { Write-Host $text; throw 'terraform plan failed' }
    $summary = [regex]::Match($text, 'Plan: .*').Value
    if (-not $summary) { $summary = 'no infrastructure change' }
    Write-Host $summary.Trim()
    $destroy = [regex]::Match($text, '(\d+) to destroy')
    $doomed = @(($text -split "`n") | Where-Object { $_ -match 'must be replaced|will be destroyed' })
    # the SSH key file on this PC is only a copy of what the state holds: writing it at another path destroys nothing
    $real = @($doomed | Where-Object { $_ -notmatch 'local_sensitive_file\.admin_key' })
    $keyOnly = ($real.Count -eq 0) -and ($doomed.Count -gt 0) -and ([int]('0' + $destroy.Groups[1].Value) -eq $doomed.Count)
    if ($destroy.Success -and [int]$destroy.Groups[1].Value -gt 0 -and -not $keyOnly) {
      $doomed | Out-Host
      # never covered by -Yes: this can delete a server and its data
      if ((Read-Host 'This plan DESTROYS the resources listed above. Type DESTROY to accept') -cne 'DESTROY') { throw 'stopped: nothing was changed' }
    }
    & "$PSScriptRoot\tf.ps1" lab apply -input=false -no-color $plan | Select-String 'Creation complete|Modifications complete|Apply complete|Error' | Out-Host
    Need 'terraform apply'
  } finally { Remove-Item $plan -Force -ErrorAction SilentlyContinue }   # the plan file contains secrets
  $script:ServerIp = (& "$PSScriptRoot\tf.ps1" lab output -raw server_public_ip | Out-String).Trim()
  $script:AppHost = (& "$PSScriptRoot\tf.ps1" lab output -raw host | Out-String).Trim()
  if (-not $script:ServerIp -or -not $script:AppHost) { throw 'Terraform returned no server address' }
}

function Wait-Cluster {
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  & icacls $SR_SSH_KEY /inheritance:r /grant:r "*${sid}:(F)" | Out-Null
  $deadline = (Get-Date).AddMinutes(20)
  while ($true) {
    $answer = (Invoke-Ssh 'test -f /opt/smartrecruit/bootstrap-done && echo BOOTSTRAP-DONE' 2>$null | Out-String)
    if ($answer -match 'BOOTSTRAP-DONE') { break }
    if ((Get-Date) -gt $deadline) {
      Invoke-Ssh 'sudo tail -n 25 /var/log/smartrecruit-bootstrap.log' | Out-Host
      throw 'the server did not finish its installation in 20 minutes (or port 22 is blocked on this network)'
    }
    Write-Host '  waiting for the server installation (5 to 10 minutes the first time)'
    Start-Sleep -Seconds 20
  }
  & "$PSScriptRoot\kubeconfig.ps1"
  $env:KUBECONFIG = "$HOME\.kube\smartrecruit-lab.yaml"
  for ($i = 0; $i -lt 40; $i++) {
    $ready = @(& kubectl get nodes --no-headers 2>$null | Where-Object { $_ -match '\sReady\s' }).Count
    if ($ready -ge 2) { break }
    Start-Sleep -Seconds 15
  }
  if ($ready -lt 2) { throw "only $ready node(s) Ready" }
  & kubectl get nodes
  & "$PSScriptRoot\tf.ps1" lab-k8s apply -auto-approve -input=false | Out-Host; Need 'terraform lab-k8s'
}

function Invoke-Workflow($repo, $name) {
  $last = 0
  $runs = (& gh run list --repo $repo --workflow $name --limit 1 --json databaseId | Out-String | ConvertFrom-Json)
  foreach ($r in $runs) { $last = $r.databaseId }
  & gh workflow run $name --repo $repo --ref $Branch | Out-Host; Need "starting $name"
  for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 4
    $runs = (& gh run list --repo $repo --workflow $name --event workflow_dispatch --limit 1 --json databaseId | Out-String | ConvertFrom-Json)
    foreach ($r in $runs) { if ($r.databaseId -gt $last) { return $r.databaseId } }
  }
  throw "$name did not start in $repo"
}
function Get-Run($repo, $id) { & gh run view $id --repo $repo --json 'status,conclusion' | Out-String | ConvertFrom-Json }
function Wait-Run($repo, $id) {
  Write-Host "  following https://github.com/$repo/actions/runs/$id"
  & gh run watch $id --repo $repo --interval 20 | Out-Null
  return ((Get-Run $repo $id).conclusion -eq 'success')
}

function Publish-WithGitHub {
  & "$PSScriptRoot\update-github-secrets.ps1"; Need 'updating the GitHub secrets'
  # the first backend release needs a web app image: start the frontend first and wait for its image
  $front = Invoke-Workflow $FrontendRepo 'Frontend CI/CD'
  for ($i = 0; $i -lt 60; $i++) {
    & aws ecr describe-images --repository-name smartrecruit/frontend --image-ids imageTag=latest --output text 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { break }
    $run = Get-Run $FrontendRepo $front
    if ($run.status -eq 'completed') { throw "the frontend pipeline ended ($($run.conclusion)) without publishing an image" }
    Start-Sleep -Seconds 15
  }
  $back = Invoke-Workflow $BackendRepo 'Backend CI/CD'
  if (-not (Wait-Run $BackendRepo $back)) { throw 'the backend pipeline failed: open the link above' }
  if (-not (Wait-Run $FrontendRepo $front)) {
    Write-Host '  running the web app release again'
    & gh run rerun $front --failed --repo $FrontendRepo; Need 're-running the frontend pipeline'
    Start-Sleep -Seconds 10
    if (-not (Wait-Run $FrontendRepo $front)) { throw 'the frontend pipeline failed: open the link above' }
  }
}

function Connect-GitHub {
  Install-Winget 'gh' 'GitHub.cli'
  & gh auth status 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) { & gh auth login --hostname github.com --git-protocol https --web; Need 'GitHub sign-in' }
}

function Publish-Release {
  if ($script:Mode -eq 'github') {
    $b = (& gh api "repos/$BackendRepo/commits/$Branch" --jq .sha | Out-String).Trim(); Need "reading $BackendRepo"
    $f = (& gh api "repos/$FrontendRepo/commits/$Branch" --jq .sha | Out-String).Trim(); Need "reading $FrontendRepo"
  } else {
    $b = (& git -C $SR_REPO rev-parse HEAD | Out-String).Trim()
    $f = (& git -C $SR_FRONTEND rev-parse HEAD | Out-String).Trim()
  }
  $tags = (Invoke-Ssh 'sudo cat /opt/smartrecruit/tags 2>/dev/null || true' | Out-String)
  if ($tags -match "BACKEND_TAG=$b" -and $tags -match "FRONTEND_TAG=$f") { Write-Host 'this version is already deployed'; return }
  if ($script:Mode -eq 'github') { Publish-WithGitHub } else { & "$PSScriptRoot\release.ps1" -TimeoutMinutes 45 }
}

function Wait-Site {
  $deadline = (Get-Date).AddMinutes(15)
  while ((Get-Date) -lt $deadline) {
    $code = (& curl.exe -s -m 10 -o NUL -w '%{http_code}' "https://$($script:AppHost)/api/v1/subscriptions/plans" | Out-String).Trim()
    if ($code -eq '200') { return }
    Start-Sleep -Seconds 15
  }
  Write-Host 'the site does not answer with a valid certificate yet' -ForegroundColor Yellow
}

try {
  . "$PSScriptRoot\common.ps1"
  Write-Host 'SmartRecruit - deployment to an AWS Academy Learner Lab' -ForegroundColor Green

  Step '1/8 Tools'
  Install-Tools

  Step '2/8 AWS keys'
  Get-Keys
  . "$PSScriptRoot\aws-env.ps1"

  Step '3/8 How the images are built'
  $script:Mode = $Build
  if ($Build -eq 'auto') {
    $script:Mode = 'github'
    if (Test-Tool 'docker') { & docker info 2>&1 | Out-Null; if ($LASTEXITCODE -eq 0) { $script:Mode = 'docker' } }
  }
  Write-Host "  $($script:Mode)"
  if ($CheckOnly) { Write-Host "`nCheck finished: tools, keys and account are fine. Nothing was created." -ForegroundColor Green; exit 0 }
  if ($script:Mode -eq 'github') {
    Write-Host "  The AWS secrets of both GitHub repositories will be replaced by account $SR_ACCOUNT's keys: pushes will deploy to THIS lab." -ForegroundColor Yellow
    Connect-GitHub
  } else {
    & docker info 2>&1 | Out-Null; Need 'Docker (is it running?)'
    if (-not (Test-Path (Join-Path $SR_FRONTEND 'angular.json'))) {
      & git clone -b $Branch "https://github.com/$FrontendRepo.git" $SR_FRONTEND; Need 'cloning the web app'
    }
    foreach ($path in $SR_REPO, $SR_FRONTEND) {
      if (& git -C $path status --porcelain) { throw "$path has uncommitted changes: commit them first (images are tagged with the commit)" }
    }
  }
  Write-Host "`nAWS account $SR_ACCOUNT, us-east-1: two t3.large servers, about `$0.19 per hour while they run."
  if (-not (Ask 'Deploy to this account?')) { Write-Host 'Stopped. Nothing was created.'; exit 0 }

  Step '4/8 AWS infrastructure (Terraform)'
  Deploy-Infrastructure
  Step '5/8 Kubernetes cluster'
  Wait-Cluster
  Step '6/8 Images and release (first time: 20 to 60 minutes)'
  Publish-Release
  Step '7/8 Checks'
  Wait-Site
  & "$PSScriptRoot\smoke-test.ps1" -HostName $script:AppHost
  $failed = $LASTEXITCODE

  Step '8/8 Demo data'
  if (-not $SkipDemo -and $failed -eq 0) {
    # demo accounts share a published password: always asked, even with -Yes
    if ((Read-Host 'Load the demo data? Only the first time; its accounts share a known password [y/N]') -match '^\s*(y|yes|o|oui)\s*$') {
      Install-Winget 'node' 'OpenJS.NodeJS.LTS'
      $env:SEED_BASE_URL = "https://$($script:AppHost)"; $env:ADMIN_EMAIL = 'admin@smartrecruit.tn'
      $env:ADMIN_PASSWORD = (& aws ssm get-parameter --name /smartrecruit/lab/admin-password --with-decryption --query Parameter.Value --output text | Out-String).Trim()
      try { & node (Join-Path $SR_REPO 'seed-demo.mjs') } finally { Remove-Item env:ADMIN_PASSWORD }
    }
  }
  Write-Host "`n============================================================" -ForegroundColor Green
  Write-Host "Application : https://$($script:AppHost)"
  Write-Host "Kibana      : https://kibana.$($script:AppHost)   (user admin)"
  Write-Host 'Admin       : admin@smartrecruit.tn'
  Write-Host 'Passwords   : . .\scripts\aws-env.ps1; aws ssm get-parameter --with-decryption --query Parameter.Value --output text --name /smartrecruit/lab/admin-password   (or kibana-password)'
  Write-Host 'Kubernetes  : $env:KUBECONFIG = "$HOME\.kube\smartrecruit-lab.yaml"; kubectl get pods -A'
  Write-Host 'Next session: run deploy-aws.bat again with the new keys. Stop: scripts\lab-stop.ps1'
  if ($failed -ne 0) { throw "$failed smoke check(s) failed" }
  exit 0
} catch {
  Write-Host "`nSTOPPED: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host 'Fix the problem and run deploy-aws.bat again: it continues from where it was.'
  exit 1
}
