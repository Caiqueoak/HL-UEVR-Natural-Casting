@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Natural Casting - Installer
set "NC_SELF=%~f0"
set "NC_ARGS=%*"
powershell -NoProfile -Command "$s = [IO.File]::ReadAllText($env:NC_SELF); Invoke-Expression $s.Substring($s.LastIndexOf('#--PowerShell--'))"
set "NC_EXIT=%ERRORLEVEL%"
echo.
if /i not "%~1"=="--no-pause" pause
exit /b %NC_EXIT%
#--PowerShell--
# Installs or updates the profile. Needs only Windows: no Python, no GitHub account.
# Always downloads the newest release.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$repository = 'Caiqueoak/HL-UEVR-Natural-Casting'
$zipName = 'HogwartsLegacy.zip'
$buildName = 'NaturalCastingBuild.json'
$metaName = 'ProfileMeta.json'
$deviceFiles = 'config.txt', 'cameras.txt', 'cvars_standard.txt', 'imgui.ini', 'data\tutorial_state.json', $metaName
$profiles = Join-Path $env:APPDATA 'UnrealVRMod'
$active = Join-Path $profiles 'HogwartsLegacy'
$backups = Join-Path $env:APPDATA 'HL-UEVR-Natural-Casting-Backups'
$installedZip = Join-Path $backups 'installed.zip'
$work = Join-Path $env:APPDATA ('HL-Natural-Staging-' + [guid]::NewGuid().ToString('N'))
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Write-Step($number, $text) { Write-Host ''; Write-Host "[$number/5] $text" }
function Write-Detail($text) { Write-Host ('  {0:HH:mm:ss}  {1}' -f (Get-Date), $text) }

function Get-Package {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Write-Detail "Asking GitHub for the newest release of $repository"
    $releases = @(Invoke-RestMethod "https://api.github.com/repos/$repository/releases?per_page=1" -UseBasicParsing)
    $release = $releases[0]
    Write-Detail "Newest release: $($release.tag_name)"
    foreach ($name in $zipName, 'HogwartsLegacy.sha256') {
        $asset = $release.assets | Where-Object { $_.name -eq $name }
        if (-not $asset) { throw "The release $($release.tag_name) has no $name" }
        Write-Detail ('Downloading {0} ({1:N1} MB)' -f $name, ($asset.size / 1MB))
        Invoke-WebRequest $asset.browser_download_url -OutFile (Join-Path $work $name) -UseBasicParsing
    }
    $zip = Join-Path $work $zipName
    Test-Checksum $zip (Join-Path $work 'HogwartsLegacy.sha256')
    return $zip
}

function Test-Checksum($file, $checksumFile) {
    $expected = ((Get-Content -LiteralPath $checksumFile -Raw).Trim() -split '\s+')[0]
    $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    if ($actual -ne $expected) { throw "SHA-256 does not match: $file" }
    Write-Detail "SHA-256 verified: $($actual.ToLower())"
}

function Read-Json($path) { [IO.File]::ReadAllText($path).TrimStart([char]0xFEFF) | ConvertFrom-Json }

function Get-BuildName($folder) {
    $path = Join-Path $folder $buildName
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $build = Read-Json $path
    return "Natural Casting $($build.version), commit $($build.commit.Substring(0, 7))"
}

function Expand-Package($zip, $folder) {
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $folder)
    $build = Read-Json (Join-Path $folder $buildName)
    $files = @($build.files.PSObject.Properties)
    foreach ($file in $files) {
        $actual = (Get-FileHash -LiteralPath (Join-Path $folder $file.Name) -Algorithm SHA256).Hash
        if ($actual -ne $file.Value) { throw "Damaged file in the ZIP: $($file.Name)" }
    }
    Write-Detail "$($files.Count) files extracted and verified"
}

function Wait-GameClosed {
    while ($running = Get-Process | Where-Object ProcessName -Match 'HogwartsLegacy|UEVR|VR.?Easy.?Injector') {
        $names = ($running.ProcessName | Sort-Object -Unique) -join ', '
        if ($env:NC_ARGS -match '--no-pause') { throw "Close the game and UEVR first: $names" }
        Read-Host "  Close the game and UEVR ($names), then press Enter" | Out-Null
    }
    Write-Detail 'The game and UEVR are closed'
}

function ConvertTo-Text($value) { ConvertTo-Json -InputObject $value -Depth 100 -Compress }

# Keeps what the player changed. A value left at the old default follows the new default.
function Merge-Settings($userFile, $newFile, $oldDefaultFile) {
    $user = Read-Json $userFile
    $new = Read-Json $newFile
    $old = if ($oldDefaultFile) { Read-Json $oldDefaultFile }
    $changed = $false
    foreach ($setting in $user.PSObject.Properties) {
        $oldValue = if ($old) { $old.PSObject.Properties[$setting.Name] }
        $newValue = $new.PSObject.Properties[$setting.Name]
        if ($oldValue -and (ConvertTo-Text $oldValue.Value) -eq (ConvertTo-Text $setting.Value)) { continue }
        if (-not $newValue) {
            if (-not $oldValue) { $new | Add-Member -NotePropertyName $setting.Name -NotePropertyValue $setting.Value; $changed = $true }
        } elseif ((ConvertTo-Text $newValue.Value) -ne (ConvertTo-Text $setting.Value)) {
            $newValue.Value = $setting.Value
            $changed = $true
        }
    }
    if ($changed) { [IO.File]::WriteAllText($newFile, (ConvertTo-Json -InputObject $new -Depth 100)) }
    return $changed
}

function Copy-PlayerSettings($stage) {
    foreach ($name in $deviceFiles) {
        $old = Join-Path $active $name
        if (Test-Path -LiteralPath $old) {
            Copy-Item -LiteralPath $old -Destination (Join-Path $stage $name) -Force
            Write-Detail "Kept your $name"
        }
    }
    $defaults = Join-Path $work 'old-defaults'
    if (Test-Path -LiteralPath $installedZip) { [IO.Compression.ZipFile]::ExtractToDirectory($installedZip, $defaults) }
    # %APPDATA% can be a short 8.3 path while the files found in it carry long names.
    $root = (Get-Item -LiteralPath $stage).FullName
    foreach ($new in Get-ChildItem -LiteralPath (Join-Path $root 'data') -Filter *.json -Recurse) {
        $name = $new.FullName.Substring($root.Length + 1)
        $user = Join-Path $active $name
        if ($deviceFiles -contains $name -or -not (Test-Path -LiteralPath $user)) { continue }
        $old = Join-Path $defaults $name
        if (-not (Test-Path -LiteralPath $old)) { $old = $null }
        if (Merge-Settings $user $new.FullName $old) { Write-Detail "Kept your changes in $name" }
    }
}

# UEVR Deluxe shows these remarks. The kept file still names the version that wrote it.
function Update-ProfileRemarks($stage) {
    $path = Join-Path $stage $metaName
    if (-not (Test-Path -LiteralPath $path)) { return }
    $meta = Read-Json $path
    $build = Read-Json (Join-Path $stage $buildName)
    $remarks = "$(Get-BuildName $stage) (HL_UEVR $($build.upstream_tag))"
    $meta | Add-Member -NotePropertyName remarks -NotePropertyValue $remarks -Force
    [IO.File]::WriteAllText($path, (ConvertTo-Json -InputObject $meta -Depth 100))
}

function Switch-Profile($stage) {
    New-Item -ItemType Directory -Force $profiles | Out-Null
    if (-not (Test-Path -LiteralPath $active)) {
        [IO.Directory]::Move($stage, $active)
        return
    }
    $backup = Join-Path $backups ('HogwartsLegacy-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    [IO.Directory]::Move($active, $backup)
    try { [IO.Directory]::Move($stage, $active) }
    catch { [IO.Directory]::Move($backup, $active); throw }
    Write-Detail "Previous profile saved in $backup"
}

function Install-Profile {
    Write-Step 1 'Getting the package...'
    $zip = Get-Package

    Write-Step 2 'Extracting and verifying...'
    $stage = Join-Path $work 'profile'
    Expand-Package $zip $stage
    $new = Get-BuildName $stage
    $current = Get-BuildName $active
    Write-Detail "Installed now: $(if ($current) { $current } elseif (Test-Path -LiteralPath $active) { 'another profile' } else { 'nothing' })"
    Write-Detail "To install:    $new"
    if ($new -eq $current -and $env:NC_ARGS -notmatch '--force') {
        Update-ProfileRemarks $active # an installer up to 0.1.1 left the text of an older version
        Write-Host ''
        Write-Host 'Already up to date. Run with --force to install it again.'
        return
    }

    Write-Step 3 'Checking that the game is closed...'
    Wait-GameClosed

    Write-Step 4 'Keeping your settings and calibration...'
    if ($current) { Copy-PlayerSettings $stage } else { Write-Detail 'First install: using the settings of the package' }
    Update-ProfileRemarks $stage

    Write-Step 5 'Replacing the profile...'
    Switch-Profile $stage
    Copy-Item -LiteralPath $zip -Destination $installedZip -Force
    Write-Host ''
    Write-Host "Installed: $new"
    Write-Host "Folder:    $active"
}

$exitCode = 0
New-Item -ItemType Directory -Force $backups, $work | Out-Null
$log = Join-Path $backups 'install.log'
Start-Transcript -LiteralPath $log -Append | Out-Null
try { Install-Profile }
catch {
    Write-Host ''
    Write-Host "ERROR: $($_.Exception.Message)"
    Write-Host 'Nothing else was changed. See the step above.'
    $exitCode = 1
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    Stop-Transcript | Out-Null
    Write-Host "Log: $log"
}
exit $exitCode
