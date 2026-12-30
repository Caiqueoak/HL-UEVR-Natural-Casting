# Records the health of the PC while the game runs, from outside the game, so that the record goes on when the game stops.
# One CSV row every few seconds. When the game stops responding, it also saves the stacks of the game's threads.
# The .dmp stays on this PC: it is a piece of the game's memory, so do not share it. The collector does not pack it.
[CmdletBinding()]
param(
    [string]$ProcessName = 'HogwartsLegacy',
    [string]$OutputDirectory = (Join-Path $env:APPDATA 'UnrealVRMod\HogwartsLegacy\data'),
    [int]$IntervalSeconds = 5,
    [int]$HangSeconds = 30
)
$ErrorActionPreference = 'Stop'
$MaxDumps = 3 # a long loading screen also stops responding, so the first dump may not be the freeze

function Watch-Game {
    $game = Wait-Game
    $started = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ')
    $csv = Join-Path $OutputDirectory "game_watch_$started.csv"
    Write-Host "Watching $ProcessName ($($game.Id)): $csv"
    $drive = if ($game.Path) { Split-Path $game.Path -Qualifier } else { $env:SystemDrive }
    $respondedAt = [DateTime]::UtcNow
    $dumps = 0
    $dumpedThisHang = $false
    while (-not $game.HasExited) {
        $game.Refresh()
        $responding = $game.Responding
        if ($responding) { $respondedAt = [DateTime]::UtcNow; $dumpedThisHang = $false }
        $hungSeconds = ([DateTime]::UtcNow - $respondedAt).TotalSeconds
        Get-Health $game $responding $drive | Export-Csv -LiteralPath $csv -Append -NoTypeInformation -Encoding UTF8
        if ($hungSeconds -ge $HangSeconds -and -not $dumpedThisHang -and $dumps -lt $MaxDumps) {
            $dumps++
            $dumpedThisHang = $true
            Save-Stacks $game (Join-Path $OutputDirectory "game_hang_$started-$dumps.dmp")
        }
        $null = $game.WaitForExit($IntervalSeconds * 1000)
    }
    Write-Host "The game ended. Exit code: $($game.ExitCode)"
}

function Wait-Game {
    Write-Host "Waiting for $ProcessName. Leave this window open."
    while ($true) {
        $game = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($game) {
            $null = $game.Handle # an open handle keeps the exit code
            return $game
        }
        Start-Sleep -Seconds 2
    }
}

# The counters come from CIM classes, because Get-Counter wants their names in the language of Windows.
function Get-Health($Game, [bool]$Responding, [string]$Drive) {
    $memory = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
    $cores = @(Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor)
    $disk = Get-CimInstance Win32_PerfFormattedData_PerfDisk_LogicalDisk -Filter "Name='$Drive'"
    $gpu = Get-Gpu
    [pscustomobject][ordered]@{
        time_utc = [DateTime]::UtcNow.ToString('o')
        responding = $Responding
        game_memory_mb = [math]::Round($Game.WorkingSet64 / 1MB)
        game_private_mb = [math]::Round($Game.PrivateMemorySize64 / 1MB)
        game_threads = $Game.Threads.Count
        game_handles = $Game.HandleCount
        available_mb = $memory.AvailableMBytes
        committed_mb = [math]::Round($memory.CommittedBytes / 1MB)
        commit_limit_mb = [math]::Round($memory.CommitLimit / 1MB)
        kernel_paged_mb = [math]::Round($memory.PoolPagedBytes / 1MB)
        kernel_nonpaged_mb = [math]::Round($memory.PoolNonpagedBytes / 1MB)
        pages_read_per_s = $memory.PagesInputPersec
        cpu_percent = ($cores | Where-Object Name -eq '_Total').PercentProcessorTime
        busiest_core_percent = ($cores | Where-Object Name -ne '_Total' | Measure-Object PercentProcessorTime -Maximum).Maximum
        disk_busy_percent = $disk.PercentDiskTime
        disk_queue = $disk.CurrentDiskQueueLength
        disk_read_mb_per_s = [math]::Round($disk.DiskReadBytesPersec / 1MB, 1)
        gpu_percent = $gpu[0]
        gpu_memory_mb = $gpu[1]
        gpu_celsius = $gpu[2]
        gpu_mhz = $gpu[3]
        gpu_watts = $gpu[4]
        gpu_limits = $gpu[5]
    }
}

# Empty on a PC without an NVIDIA card. gpu_limits says why the clock is held down: see nvidia-smi --help-query-gpu.
function Get-Gpu {
    if (-not (Get-Command nvidia-smi -ErrorAction SilentlyContinue)) { return @('') * 6 }
    $line = nvidia-smi --query-gpu=utilization.gpu,memory.used,temperature.gpu,clocks.gr,power.draw,clocks_event_reasons.active --format=csv,noheader,nounits |
        Select-Object -First 1
    "$line" -split ',\s*'
}

function Save-Stacks($Game, [string]$Path) {
    Add-Type -Namespace NaturalCasting -Name Dump -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("dbghelp.dll", SetLastError = true)]
public static extern bool MiniDumpWriteDump(System.IntPtr process, uint id, Microsoft.Win32.SafeHandles.SafeFileHandle file,
    uint type, System.IntPtr exception, System.IntPtr user, System.IntPtr callback);
'@
    $threadsAndModules = 0x1000 -bor 0x20 # MiniDumpWithThreadInfo, MiniDumpWithUnloadedModules
    $file = [IO.File]::Create($Path)
    try {
        $saved = [NaturalCasting.Dump]::MiniDumpWriteDump($Game.Handle, $Game.Id, $file.SafeFileHandle, $threadsAndModules, 0, 0, 0)
        $code = [Runtime.InteropServices.Marshal]::GetHRForLastWin32Error()
    } finally { $file.Dispose() }
    if ($saved) { Write-Host "The game stopped responding. Stacks saved: $Path" }
    else { Write-Warning ("The game stopped responding, but its stacks were not saved (0x{0:X8})." -f $code) }
}

$null = New-Item -ItemType Directory -Path $OutputDirectory -Force
Watch-Game
