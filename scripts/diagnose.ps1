param(
    [ValidateRange(2, 7200)][int]$DurationSeconds = 120,
    [ValidateRange(1, 10)][int]$IntervalSeconds = 2,
    [ValidateSet('street', 'car', 'boat', 'shooting', 'long', 'idle', 'auto')][string]$Scenario = 'idle',
    [string]$CandidateDirectory,
    [string]$OutputDirectory = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'ZAYKKO Runtime\diagnostics')
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
$output = Join-Path $OutputDirectory "$stamp-$Scenario.csv"
$scenarios = @('interior', 'street', 'city-car', 'fast-car', 'shooting', 'aiming', 'cutscene', 'white-npc')
$scenarioIndex = 0
$markerHeld = $false
if ($Scenario -eq 'auto') {
    if (-not ('ZaykkoScenarioKeys' -as [type])) {
        Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public static class ZaykkoScenarioKeys { [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int key); }'
    }
    $markers = Join-Path $OutputDirectory "$stamp-markers.csv"
    [pscustomobject]@{ Utc = (Get-Date).ToUniversalTime().ToString('o'); Scenario = $scenarios[$scenarioIndex] } |
        Export-Csv -LiteralPath $markers -NoTypeInformation
}
$buildHash = $null
if ($CandidateDirectory) {
    $engineText = Join-Path $CandidateDirectory 'engine.txt'
    if (!(Test-Path -LiteralPath $engineText)) { throw "Candidate engine.txt missing: $engineText" }
    $lines = @(Get-Content -LiteralPath $engineText)
    if ($lines.Count -lt 2 -or $lines[1] -notmatch '^[0-9a-fA-F]{64}$') { throw 'Candidate engine hash is invalid' }
    $buildHash = $lines[1].ToLowerInvariant()
}
$profilePath = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'Leila\config.json'
$profile = if (Test-Path -LiteralPath $profilePath) { Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json } else { $null }
$nvidia = Get-Command nvidia-smi -ErrorAction SilentlyContinue
$end = (Get-Date).AddSeconds($DurationSeconds)
$samples = 0

while ((Get-Date) -lt $end) {
    $sampleStarted = Get-Date
    $utc = (Get-Date).ToUniversalTime().ToString('o')
    $memory = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
    $processes = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.Name -match '^(victory|leila)(#\d+)?$' })
    $runtime = $processes | Where-Object { $_.Name -match '^victory' } | Select-Object -First 1
    $launcher = $processes | Where-Object { $_.Name -match '^leila' } | Select-Object -First 1

    $gpuUtil = $null
    $gpuUsed = $null
    $gpuTotal = $null
    if ($nvidia) {
        $gpuLine = & $nvidia.Source --query-gpu=utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>$null | Select-Object -First 1
        if ($gpuLine -match '^\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)') {
            $gpuUtil = [int]$Matches[1]
            $gpuUsed = [int]$Matches[2]
            $gpuTotal = [int]$Matches[3]
        }
    }

    # These are process and system counters, not GPU execution time or hard-fault counts.
    [pscustomobject]@{
        Utc = $utc
        Scenario = $(if ($Scenario -eq 'auto') { $scenarios[$scenarioIndex] } else { $Scenario })
        RuntimeBuildSha256 = $buildHash
        DlssMode = $profile.options.dlss
        FrameGeneration = $profile.options.frameGen
        FrameGenerationMultiplier = $profile.options.frameGenX
        Resolution = $profile.options.resolution
        RuntimePid = $runtime.IDProcess
        RuntimeCpuPercentOfOneCore = $runtime.PercentProcessorTime
        RuntimeWorkingSetMiB = $(if ($runtime) { [math]::Round($runtime.WorkingSet / 1MB, 1) })
        RuntimePrivateMiB = $(if ($runtime) { [math]::Round($runtime.PrivateBytes / 1MB, 1) })
        RuntimeReadMiBps = $(if ($runtime) { [math]::Round($runtime.IOReadBytesPersec / 1MB, 2) })
        RuntimeWriteMiBps = $(if ($runtime) { [math]::Round($runtime.IOWriteBytesPersec / 1MB, 2) })
        RuntimePageFaultsPerSec = $runtime.PageFaultsPersec
        LauncherPid = $launcher.IDProcess
        LauncherCpuPercentOfOneCore = $launcher.PercentProcessorTime
        LauncherWorkingSetMiB = $(if ($launcher) { [math]::Round($launcher.WorkingSet / 1MB, 1) })
        AvailablePhysicalMiB = $memory.AvailableMBytes
        SystemCommitMiB = [math]::Round($memory.CommittedBytes / 1MB, 1)
        SystemCommitLimitMiB = [math]::Round($memory.CommitLimit / 1MB, 1)
        SystemPageReadsPerSec = $memory.PageReadsPersec
        GpuUtilPercentSystemWide = $gpuUtil
        GpuDedicatedUsedMiBSystemWide = $gpuUsed
        GpuDedicatedTotalMiB = $gpuTotal
        RenderedFps = $null
        DisplayedFps = $null
        GeneratedFps = $null
    } | Export-Csv -LiteralPath $output -NoTypeInformation -Append
    $samples++
    $remainingMs = [math]::Floor(1000 * ($IntervalSeconds - ((Get-Date) - $sampleStarted).TotalSeconds))
    if ($Scenario -eq 'auto') {
        while ($remainingMs -gt 0 -and (Get-Date) -lt $end) {
            # F10 advances the scenario without leaving the game. Sampling
            # during the interval catches normal short key presses.
            $down = ([ZaykkoScenarioKeys]::GetAsyncKeyState(0x79) -band 0x8000) -ne 0
            if ($down -and -not $markerHeld) {
                $scenarioIndex = ($scenarioIndex + 1) % $scenarios.Count
                [pscustomobject]@{ Utc = (Get-Date).ToUniversalTime().ToString('o'); Scenario = $scenarios[$scenarioIndex] } |
                    Export-Csv -LiteralPath $markers -NoTypeInformation -Append
                Write-Output "Scenario: $($scenarios[$scenarioIndex])"
            }
            $markerHeld = $down
            $pause = [math]::Min(100, $remainingMs)
            Start-Sleep -Milliseconds $pause
            $remainingMs = [math]::Floor(1000 * ($IntervalSeconds - ((Get-Date) - $sampleStarted).TotalSeconds))
        }
    } elseif ($remainingMs -gt 0 -and (Get-Date) -lt $end) {
        Start-Sleep -Milliseconds $remainingMs
    }
}

Write-Output "$output ($samples samples)"
