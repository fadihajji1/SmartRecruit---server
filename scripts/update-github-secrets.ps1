<#
.SYNOPSIS
  Copies the current Learner Lab keys into the GitHub secrets of both repositories (the lab keys change every session).
  Needs the GitHub CLI, signed in once by the user:  gh auth login
#>
param([string[]]$Repos = @('MortadhaBoufaied/SmartRecruit-backend', 'MortadhaBoufaied/SmartRecruit-frontend'))
. "$PSScriptRoot\aws-env.ps1"
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'GitHub CLI not found: winget install GitHub.cli, then gh auth login' }
& gh auth status 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not signed in: ask the user to run gh auth login' }
foreach ($repo in $Repos) {
  # values go through stdin, never on the command line
  $env:AWS_ACCESS_KEY_ID | & gh secret set AWS_ACCESS_KEY_ID --repo $repo
  $env:AWS_SECRET_ACCESS_KEY | & gh secret set AWS_SECRET_ACCESS_KEY --repo $repo
  $env:AWS_SESSION_TOKEN | & gh secret set AWS_SESSION_TOKEN --repo $repo
  & gh variable set AWS_REGION --body 'us-east-1' --repo $repo
  Write-Host "updated $repo" -ForegroundColor Green
}
