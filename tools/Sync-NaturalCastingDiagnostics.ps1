# Upload only opt-in Natural Casting diagnostic sessions to the public diagnostics branch.
[CmdletBinding()]
param([string]$Profile = (Join-Path $env:APPDATA 'UnrealVRMod\HogwartsLegacy'))
$ErrorActionPreference = 'Stop'
$Repository = 'Caiqueoak/HL-UEVR-Natural-Casting'
$Branch = 'gesture-diagnostics'

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'Install GitHub CLI (winget install GitHub.cli), then run gh auth login and retry.'
}
gh auth status --hostname github.com
if ($LASTEXITCODE -ne 0) { throw 'Run gh auth login once, then retry.' }

function Publish-Json([string]$Path, $Value) {
    $json = ConvertTo-Json -InputObject $Value -Depth 16 -Compress
    $bytes = [Text.Encoding]::UTF8.GetBytes($json)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $hash = ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
    $destination = "$Path-$hash.json"
    $endpoint = "repos/$Repository/contents/$destination"
    # A content-addressed path makes retries safe and never overwrites another session.
    $oldPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $null = & gh api "$endpoint" -f "ref=$Branch" --method GET 2>$null
        $exists = $LASTEXITCODE -eq 0
    } finally { $ErrorActionPreference = $oldPreference }
    if ($exists) { return }
    $body = @{message="diagnostics: $destination [skip ci]"; branch=$Branch; content=[Convert]::ToBase64String($bytes)}
    $temp = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllText($temp, (ConvertTo-Json $body -Compress), (New-Object Text.UTF8Encoding $false))
        $null = & gh api $endpoint --method PUT --input $temp
        if ($LASTEXITCODE -ne 0) { throw "Upload failed: $destination. Local diagnostics are unchanged; retry safely." }
        Write-Host "Uploaded $destination"
    } finally { Remove-Item -LiteralPath $temp -Force }
}

# Capture exact installed build identity and the subset of injector errors relevant
# to casting. Do not publish the full injector log, other profile files or paths.
$buildPath = Join-Path $Profile 'NaturalCastingBuild.json'
if (-not (Test-Path -LiteralPath $buildPath)) { throw 'Missing NaturalCastingBuild.json; install the complete diagnostic profile.' }
$build = Get-Content -LiteralPath $buildPath -Raw | ConvertFrom-Json
Publish-Json "builds/$($build.commit)" @{version=$build.version; commit=$build.commit; upstream_tag=$build.upstream_tag; upstream_sha256=$build.upstream_sha256; files=$build.files}
$injectorLog = Join-Path $Profile 'log.txt'
if (Test-Path -LiteralPath $injectorLog) {
    $lines = @(Get-Content -LiteralPath $injectorLog | Where-Object {
        $_ -match 'Natural Casting|individual_casting\.lua|natural_casting\.lua|natural_motion\.lua|spells\.lua'
    } | Select-Object -Last 1000 | ForEach-Object {
        $_ -replace '(?i)[A-Z]:\\Users\\[^\\\s]+', '[user-profile]'
    })
    if ($lines.Count -gt 0) {
        Publish-Json "builds/$($build.commit)/casting-errors" @{version=$build.version; commit=$build.commit; lines=$lines}
    }
}

$files = @(Get-ChildItem -LiteralPath (Join-Path $Profile 'data') -Filter 'natural_casting_diagnostics_*.json' -File)
if ($files.Count -eq 0) { throw 'No alpha.13 diagnostic sessions found. Enable Record Gesture Diagnostics, play, and close the game before syncing.' }
foreach ($file in $files) {
    $session = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
    if ($session.session -notmatch '^\d{8}T\d{6}Z$' -or $session.version -notlike '*Natural Casting alpha.*') {
        throw "Unexpected diagnostic schema: $($file.Name)"
    }
    $prefix = "sessions/$($session.session)"
    Publish-Json "$prefix/events" @{version=$session.version; session=$session.session; installed_build_at_sync=$build.commit; events=@($session.events)}
    $traces = @($session.traces | Where-Object { $null -ne $_ })
    for ($i=0; $i -lt $traces.Count; $i+=5) {
        $last = [Math]::Min($i+4,$traces.Count-1)
        Publish-Json "$prefix/traces-$i" @{version=$session.version; session=$session.session; traces=@($traces[$i..$last])}
    }
}
Write-Host "Done: https://github.com/$Repository/tree/$Branch/sessions"
