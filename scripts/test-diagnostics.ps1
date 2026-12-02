$ErrorActionPreference = 'Stop'
$name = "zaykko-diag-$PID"
$fixture = Join-Path $env:TEMP "$name.log"
$output = Join-Path $env:TEMP $name
New-Item -ItemType Directory -Force -Path $output | Out-Null
try {
    @'
2026-12-02T12:00:00.000000Z  INFO victory_gpu::host: 12.5 fps, 80.0 ms/frame (58.0 preparing: copies 30.0 ms 8.0 MB, textures 3.0 ms 2.0 MB; 1.0 on the GPU; 12.0 copying back 2.0 MB), 5000 draws/frame
2026-12-02T12:00:01.000000Z  INFO victory_gpu::frame_times: frame times: 12 frames, median 80.0 ms, p95 110.0, p99 120.0, longest 120.0; 9 over 50 ms, 2 over 100 ms
'@ | Set-Content -LiteralPath $fixture -Encoding ascii
    & (Join-Path $PSScriptRoot 'analyze-runtime-log.ps1') -LogPath $fixture -OutputDirectory $output | Out-Null
    $hostRows = @(Import-Csv -LiteralPath (Join-Path $output "$name-host.csv"))
    $frameRows = @(Import-Csv -LiteralPath (Join-Path $output "$name-frame-times.csv"))
    if ($hostRows.Count -ne 1 -or $hostRows[0].BasePresentFps -ne '12.5' -or
        $hostRows[0].CpuCopyPrepareMs -ne '30' -or $hostRows[0].GeneratedFps -ne '' -or
        $frameRows.Count -ne 1 -or $frameRows[0].Over100Ms -ne '2') {
        throw 'Diagnostic log parsing or frame-type labeling regressed.'
    }
    Write-Output 'Diagnostic parser test passed.'
} finally {
    Remove-Item -LiteralPath $fixture -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $output -File -ErrorAction SilentlyContinue | Remove-Item -Force
    Remove-Item -LiteralPath $output -ErrorAction SilentlyContinue
}
