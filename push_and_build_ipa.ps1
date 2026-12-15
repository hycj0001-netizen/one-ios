# Push the ONE iOS project to GitHub and let Actions build the unsigned IPA.
# Required: git + a GitHub token with repo & workflow scope.
# Usage:
#   $env:GITHUB_TOKEN = "ghp_xxx"
#   powershell -ExecutionPolicy Bypass -File push_and_build_ipa.ps1
# or
#   powershell -ExecutionPolicy Bypass -File push_and_build_ipa.ps1 -Token ghp_xxx -RepoName one-ios

param(
    [string]$Token = $env:GITHUB_TOKEN,
    [string]$RepoName = "one-ios"
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$pbx = Join-Path $root "ONE.xcodeproj\project.pbxproj"

function Fail($m) { Write-Host ""; Write-Host "ERROR: $m" -ForegroundColor Red; exit 1 }

if (-not (Test-Path $pbx)) { Fail "ONE.xcodeproj not found under $root" }
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Fail "git not found" }

if ([string]::IsNullOrWhiteSpace($Token)) {
    Write-Host "Need a GitHub token with repo + workflow scopes."
    Write-Host "Create one at https://github.com/settings/tokens"
    $Token = Read-Host "Paste token"
}
if ([string]::IsNullOrWhiteSpace($Token)) { Fail "no token" }

$headers = @{
    Authorization = "Bearer $Token"
    "X-GitHub-Api-Version" = "2022-11-28"
    "User-Agent" = "one-ios-build"
    Accept = "application/vnd.github+json"
}

try {
    $me = Invoke-RestMethod -Uri "https://api.github.com/user" -Headers $headers -TimeoutSec 20
} catch {
    Fail "GitHub auth failed: $($_.Exception.Message)"
}
$user = $me.login
Write-Host "GitHub user: $user"

# --- ensure repo exists ---
$repoUrl = "https://api.github.com/repos/$user/$RepoName"
$exists = $false
try {
    Invoke-RestMethod -Uri $repoUrl -Headers $headers -TimeoutSec 20 | Out-Null
    $exists = $true
} catch {
    $exists = $false
}
if (-not $exists) {
    $body = @{ name = $RepoName; private = $true; auto_init = $false } | ConvertTo-Json
    try {
        Invoke-RestMethod -Uri "https://api.github.com/user/repos" -Method Post `
            -Headers $headers -ContentType "application/json" -Body $body -TimeoutSec 30 | Out-Null
        Write-Host "Created repo: $user/$RepoName"
    } catch {
        Fail "Cannot create repo: $($_.Exception.Message)"
    }
} else {
    Write-Host "Repo exists: $user/$RepoName"
}

# --- git init / commit / push ---
Push-Location $root
try {
    if (-not (Test-Path ".git")) {
        git init | Out-Null
        try { git symbolic-ref HEAD refs/heads/main } catch { }
    }
    git config user.name $user
    git config user.email "$user@users.noreply.github.com"
    git add -A
    try { git commit -m "ONE iOS client" | Out-Null } catch { }
    try { git remote remove origin | Out-Null } catch { }
    $pushUrl = "https://x-access-token:$Token@github.com/$user/$RepoName.git"
    git remote add origin $pushUrl
    git branch -M main 2>$null
    git push -u origin main --force 2>&1 | Out-Host
    if ($LASTEXITCODE -ne 0) { Fail "git push failed" }
} finally {
    Pop-Location
}

Start-Sleep -Seconds 8

# --- wait for the workflow run ---
$runId = $null
$concl = ""
Write-Host "Waiting for GitHub Actions (macos-14) ..."
for ($i = 0; $i -lt 90; $i++) {
    Start-Sleep -Seconds 12
    try {
        $runs = Invoke-RestMethod -Uri "https://api.github.com/repos/$user/$RepoName/actions/runs?per_page=8" `
            -Headers $headers -TimeoutSec 20
    } catch {
        Write-Host "  poll failed: $($_.Exception.Message)"
        continue
    }
    $run = $runs.workflow_runs | Where-Object { $_.head_branch -eq "main" } | Select-Object -First 1
    if (-not $run) { Write-Host "  waiting for run to appear..."; continue }
    Write-Host ("  run #{0}: {1} / {2}" -f $run.run_number, $run.status, $run.conclusion)
    if ($run.status -eq "completed") {
        $runId = $run.id
        $concl = $run.conclusion
        break
    }
}

if (-not $runId) { Fail "timeout waiting for Actions" }
if ($concl -ne "success") {
    Fail "workflow did not succeed (conclusion=$concl). Open https://github.com/$user/$RepoName/actions to see logs."
}

# --- download artifact ---
try {
    $arts = Invoke-RestMethod -Uri "https://api.github.com/repos/$user/$RepoName/actions/runs/$runId/artifacts" `
        -Headers $headers -TimeoutSec 20
} catch {
    Fail "list artifacts failed: $($_.Exception.Message)"
}
if (-not $arts.artifacts -or $arts.artifacts.Count -eq 0) { Fail "no artifacts" }
$artUrl = $arts.artifacts[0].archive_download_url
$zipPath = Join-Path $root "artifact.zip"
Write-Host "Downloading artifact..."
Invoke-WebRequest -Uri $artUrl -Headers $headers -OutFile $zipPath -TimeoutSec 120

$outDir = Join-Path $root "artifact_out"
if (Test-Path $outDir) { Remove-Item $outDir -Recurse -Force }
Expand-Archive -Path $zipPath -DestinationPath $outDir -Force
$ipa = Get-ChildItem $outDir -Recurse -Filter *.ipa | Select-Object -First 1
if (-not $ipa) { Fail "ipa not found in artifact" }
$final = Join-Path $root "ONE-unsigned.ipa"
Copy-Item $ipa.FullName $final -Force
Write-Host ""
Write-Host "OK: $final" -ForegroundColor Green
Write-Host "Sign it with Sideloadly / AltStore using your Apple ID."
