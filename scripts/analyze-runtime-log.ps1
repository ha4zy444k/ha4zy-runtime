param(
    [string]$InstallDirectory = (Join-Path $env:LOCALAPPDATA 'Leila'),
    [string]$LogPath,
    [string]$OutputDirectory = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'ZAYKKO Runtime\diagnostics'),
    [ValidateRange(0, 100000)][int]$MinimumDraws = 1000
)

$ErrorActionPreference = 'Stop'
$log = if ($LogPath) {
    Get-Item -LiteralPath $LogPath -ErrorAction Stop
} else {
    Get-ChildItem -LiteralPath (Join-Path $InstallDirectory 'logs') -Filter 'game-*.log' -File |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
}
if (-not $log) { throw 'No game log found.' }
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$stem = [IO.Path]::GetFileNameWithoutExtension($log.Name)
$framesPath = Join-Path $OutputDirectory "$stem-frame-times.csv"
$hostPath = Join-Path $OutputDirectory "$stem-host.csv"

$ansi = [regex]::new('\x1b\[[0-9;]*m', 'Compiled')
$hostPattern = [regex]::new('(?<fps>[\d.]+) fps, (?<ms>[\d.]+) ms/frame \((?<cpu>[\d.]+) preparing: copies (?<copy>[\d.]+) ms (?<copyMb>[\d.]+) MB, textures (?<texture>[\d.]+) ms (?<textureMb>[\d.]+) MB; (?<gpuWait>[\d.]+) on the GPU; (?<back>[\d.]+) copying back [\d.]+ MB\), (?<draws>[\d.]+) draws/frame', 'Compiled')
$framePattern = [regex]::new('frame times: (?<count>\d+) frames, median (?<p50>[\d.]+) ms, p95 (?<p95>[\d.]+), p99 (?<p99>[\d.]+), longest (?<max>[\d.]+); (?<over50>\d+) over 50 ms, (?<over100>\d+) over 100 ms', 'Compiled')
$hostRows = [Collections.Generic.List[object]]::new()
$frames = [Collections.Generic.List[object]]::new()
$reader = [IO.StreamReader]::new($log.FullName)
try {
    while (($line = $reader.ReadLine()) -ne $null) {
        $line = $ansi.Replace($line, '')
        if ($line.Length -lt 20) { continue }
        $utc = $line.Substring(0, [Math]::Min(27, $line.Length))
        if ($line.Contains(' fps, ')) {
            $m = $hostPattern.Match($line)
            if ($m.Success -and [double]::Parse($m.Groups['draws'].Value, [cultureinfo]::InvariantCulture) -ge $MinimumDraws) {
                $number = { param($name) [double]::Parse($m.Groups[$name].Value, [cultureinfo]::InvariantCulture) }
                $hostRows.Add([pscustomobject]@{
                    Utc = $utc
                    BasePresentFps = & $number 'fps'
                    BaseFrameMs = & $number 'ms'
                    CpuPrepareMs = & $number 'cpu'
                    CpuCopyPrepareMs = & $number 'copy'
                    CpuTexturePrepareMs = & $number 'texture'
                    CopyMiB = & $number 'copyMb'
                    TextureMiB = & $number 'textureMb'
                    HostWaitForGpuMs = & $number 'gpuWait'
                    CopyBackMs = & $number 'back'
                    DrawsPerFrame = & $number 'draws'
                    DisplayedFps = $null
                    GeneratedFps = $null
                })
            }
        } elseif ($line.Contains('frame times: ')) {
            $m = $framePattern.Match($line)
            if ($m.Success) {
                $frames.Add([pscustomobject]@{
                    Utc = $utc
                    BaseFrames = [int]$m.Groups['count'].Value
                    P50Ms = [double]::Parse($m.Groups['p50'].Value, [cultureinfo]::InvariantCulture)
                    P95Ms = [double]::Parse($m.Groups['p95'].Value, [cultureinfo]::InvariantCulture)
                    P99Ms = [double]::Parse($m.Groups['p99'].Value, [cultureinfo]::InvariantCulture)
                    LongestMs = [double]::Parse($m.Groups['max'].Value, [cultureinfo]::InvariantCulture)
                    Over50Ms = [int]$m.Groups['over50'].Value
                    Over100Ms = [int]$m.Groups['over100'].Value
                })
            }
        }
    }
} finally { $reader.Dispose() }

if ($hostRows.Count) { $hostRows | Export-Csv -LiteralPath $hostPath -NoTypeInformation }
if ($frames.Count) { $frames | Export-Csv -LiteralPath $framesPath -NoTypeInformation }
Write-Output "Log: $($log.FullName)"
Write-Output "Base-present windows: $($hostRows.Count) -> $hostPath"
Write-Output "Base-frame-time windows: $($frames.Count) -> $framesPath"
Write-Output 'Displayed/generated FPS and true GPU execution time are not present in this log.'
