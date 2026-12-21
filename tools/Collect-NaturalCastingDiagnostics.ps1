# Create a local diagnostic ZIP for the Hogwarts Legacy UEVR profile.
[CmdletBinding()]
param(
    [string]$Profile = (Join-Path $env:APPDATA 'UnrealVRMod\HogwartsLegacy'),
    [string]$OutputDirectory = ([Environment]::GetFolderPath('Desktop'))
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Profile -PathType Container)) {
    throw "Profile directory not found: $Profile"
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$null = New-Item -ItemType Directory -Path $OutputDirectory -Force
$timestamp = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
$destination = Join-Path $OutputDirectory "HogwartsLegacy-Diagnostics-$timestamp.zip"
$temporary = "$destination.partial"
$archive = [IO.Compression.ZipFile]::Open($temporary, [IO.Compression.ZipArchiveMode]::Create)
$inventory = [Collections.Generic.List[object]]::new()
$issues = [Collections.Generic.List[string]]::new()
$entries = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

function Add-DiagnosticFile([IO.FileInfo]$File, [string]$Entry) {
    if (($File.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not $entries.Add($Entry)) { return }
    try {
        $source = [IO.File]::Open($File.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            $zipEntry = $archive.CreateEntry($Entry, [IO.Compression.CompressionLevel]::Optimal)
            $stream = $zipEntry.Open()
            try { $source.CopyTo($stream) } finally { $stream.Dispose() }
        } finally { $source.Dispose() }
        $inventory.Add([ordered]@{ path = $Entry; bytes = $File.Length; modified_utc = $File.LastWriteTimeUtc.ToString('o') })
    } catch { $issues.Add("$Entry : $($_.Exception.Message)") }
}

function Add-DiagnosticTree([string]$Root, [string]$Prefix, [scriptblock]$Include) {
    if (-not (Test-Path -LiteralPath $Root -PathType Container)) { return }
    $directory = Get-Item -LiteralPath $Root
    if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) { return }
    foreach ($file in Get-ChildItem -LiteralPath $Root -File -Force) {
        if (& $Include $file) { Add-DiagnosticFile $file "$Prefix/$($file.Name)" }
    }
    foreach ($child in Get-ChildItem -LiteralPath $Root -Directory -Force) {
        if ($child.Name -notin 'BrowserCache','EBWebView','WebView2','SaveGames' -and -not ($child.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Add-DiagnosticTree $child.FullName "$Prefix/$($child.Name)" $Include
        }
    }
}

function Add-Json([string]$Name, $Value) {
    $entry = $archive.CreateEntry($Name)
    $writer = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
    try { $writer.Write((ConvertTo-Json -InputObject $Value -Depth 12)) } finally { $writer.Dispose() }
}

$logFilter = { param($file) $file.Name -match '(?i)\.log(?:\.\d+)?$|^log.*\.txt$|(?:log|trace|diagnostic|motion|gesture|recording).*\.(?:txt|json|jsonl|csv)$' }
try {
    Add-DiagnosticTree $Profile 'uevr/profile' $logFilter
    Add-DiagnosticTree (Join-Path $Profile 'data') 'uevr/profile/data' { param($f) $f.Extension -in '.json', '.jsonl', '.csv' -or $f.Name -in 'sim_input_bridge.status','sim_input_bridge.queue' }
    foreach ($name in 'NaturalCastingBuild.json','ProfileMeta.json','config.txt','config_AFW.txt','cameras.txt','cvars_data.txt','cvars_standard.txt','imgui.ini') {
        $file = Join-Path $Profile $name
        if (Test-Path -LiteralPath $file -PathType Leaf) { Add-DiagnosticFile (Get-Item -LiteralPath $file) "uevr/profile/$name" }
    }
    # Deluxe Local Profile may use a different profile directory. Search only
    # known injector roots and exact HogwartsLegacy directory names.
    $candidates = @($Profile)
    foreach ($root in @((Join-Path $env:APPDATA 'UnrealVRMod'), (Join-Path $env:LOCALAPPDATA 'UnrealVRMod'), (Join-Path $env:APPDATA 'UEVRDeluxe'), (Join-Path $env:LOCALAPPDATA 'UEVRDeluxe'), (Join-Path $env:LOCALAPPDATA 'UEVRInstaller'))) {
        if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        foreach ($dir in Get-ChildItem -LiteralPath $root -Directory -Recurse -Depth 4 -ErrorAction SilentlyContinue) {
            if ($dir.Name -eq 'HogwartsLegacy' -and ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0 -and $dir.FullName -notin $candidates) {
                $candidates += $dir.FullName
                $prefix = "uevr/alternate-$($candidates.Count-1)"
                Add-DiagnosticTree $dir.FullName $prefix $logFilter
                Add-DiagnosticTree (Join-Path $dir.FullName 'data') "$prefix/data" { param($f) $f.Name -in 'hogwarts_legacy_config.json','sim_input_bridge.status','sim_input_bridge.queue' }
                $manifest = Join-Path $dir.FullName 'NaturalCastingBuild.json'
                if (Test-Path -LiteralPath $manifest -PathType Leaf) { Add-DiagnosticFile (Get-Item -LiteralPath $manifest) "$prefix/NaturalCastingBuild.json" }
            }
        }
    }
    Add-DiagnosticTree (Join-Path $env:APPDATA 'UEVRDeluxe') 'uevr/deluxe' $logFilter
    Add-DiagnosticTree (Join-Path $env:LOCALAPPDATA 'UEVRInstaller') 'uevr/installer' $logFilter
    foreach ($file in Get-ChildItem -LiteralPath (Split-Path $Profile -Parent) -File -Force) {
        if (& $logFilter $file) { Add-DiagnosticFile $file "uevr/$($file.Name)" }
    }
    foreach ($game in 'HogwartsLegacy','Hogwarts Legacy') {
        $saved = Join-Path $env:LOCALAPPDATA "$game\Saved"
        Add-DiagnosticTree (Join-Path $saved 'Logs') "game/$game/logs" { param($f) $true }
        Add-DiagnosticTree (Join-Path $saved 'Config') "game/$game/config" { param($f) $f.Extension -eq '.ini' }
        Add-DiagnosticTree (Join-Path $saved 'Crashes') "game/$game/crashes" { param($f) $f.Extension -in '.xml','.log','.txt','.ini','.json' }
    }
    $system = [ordered]@{ collected_utc = [DateTime]::UtcNow.ToString('o'); os = [Environment]::OSVersion.VersionString; powershell = $PSVersionTable.PSVersion.ToString(); game_running = [bool](Get-Process HogwartsLegacy -ErrorAction SilentlyContinue) }
    $bridge = Join-Path $Profile 'plugins\sim_input_bridge_UE.dll'
    if (Test-Path -LiteralPath $bridge -PathType Leaf) { $system.all_in_one_bridge_sha256 = (Get-FileHash -LiteralPath $bridge -Algorithm SHA256).Hash }
    $system.profile_candidates = @($candidates | ForEach-Object { [ordered]@{ directory = $_; manifest_present = (Test-Path -LiteralPath (Join-Path $_ 'NaturalCastingBuild.json')); runtime_log_present = (Test-Path -LiteralPath (Join-Path $_ 'log.txt')) } })
    $system.voice_files = @(
        foreach ($name in 'plugins/voice_recognizer.dll','plugins/voice/vosk/libvosk.dll','plugins/voice/vosk/keywords.txt','plugins/voice/vosk/model/am/final.mdl') {
            $path = Join-Path $Profile $name
            if (Test-Path -LiteralPath $path -PathType Leaf) {
                [ordered]@{ path = $name; sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }
            } else { [ordered]@{ path = $name; missing = $true } }
        }
    )
    try { $system.microphone_permission = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone' -ErrorAction Stop).Value } catch { $issues.Add('Microphone permission query unavailable') }
    $sessions = @($inventory | Where-Object path -match 'natural_casting_diagnostics')
    $system.diagnostic_sessions = $sessions
    if (-not $sessions.Count) { $issues.Add('No runtime diagnostic session found in any candidate profile') }
    elseif (-not ($sessions | Where-Object { ([DateTime]::UtcNow - [DateTime]::Parse($_.modified_utc).ToUniversalTime()).TotalMinutes -lt 30 })) {
        $issues.Add('All runtime diagnostic sessions are older than 30 minutes')
    }
    try { $system.gpu = @(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion) } catch { $issues.Add('GPU query failed') }
    try { $system.cpu = @(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors) } catch { $issues.Add('CPU query failed') }
    try { $system.openxr_runtime = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Khronos\OpenXR\1' -ErrorAction Stop).ActiveRuntime } catch { $issues.Add('Registered OpenXR runtime unavailable') }
    Add-Json 'system.json' $system
    Add-Json 'inventory.json' ([ordered]@{ files = $inventory.ToArray(); issues = $issues.ToArray() })
} finally { $archive.Dispose() }
Move-Item -LiteralPath $temporary -Destination $destination
Write-Host "Diagnostic ZIP: $destination"
if ($issues.Count) { Write-Warning "$($issues.Count) collection issues; see inventory.json." }
if (-not ($inventory | Where-Object path -match 'natural_casting_diagnostics')) {
    Write-Warning 'No runtime session found. Verify the Diagnostics status in the injected profile, then collect again while the game is running.'
}
