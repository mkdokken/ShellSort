# Queue for the two remaining N = 46 candidates, {1,4,7,9,26,41} and {1,4,7,9,26,45} (run 2026-12-04/05 on a
# Core i9-9900 with 64 GB: both 394, 5,470 s and 17,032 s; results/lay46_*.out|err, results/queue46.log).
# Their layered DPs need 57.4 / 60.7 GB with two levels in memory, so they run with the streaming
# option (LAY_STREAM, src/layered.h): one level in memory, the level being computed written to disk
# (47.6 / 33.1 GB).
#
#   powershell -File scripts\run46_stream.ps1 [-WaitPid <pid>] [-TestLog <file>]
#
# Waits for process WaitPid (the {1,4,7,9,26} run) to exit and, if TestLog is given, for that log of the
# streaming-vs-original comparison to report "FAILURES: 0"; then runs both candidates one after the other at
# below-normal priority. Output: results\lay46_<gaps>.out (value) and .err (per-level progress).
param([int]$WaitPid = 0, [string]$TestLog = '')
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$exe = Join-Path $root 'bin\shellwc_big.exe'         # build.ps1: -DLAYERED_MAX_BYTES=200e9
$sdir = Join-Path $root 'stream_tmp'
New-Item -ItemType Directory -Force $sdir | Out-Null
(Get-Process -Id $PID).PriorityClass = 'BelowNormal'  # inherited by the DP processes
function Write-QueueLog($m) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m" }

if ($WaitPid -gt 0) {
    Write-QueueLog "waiting for pid $WaitPid"
    while (Get-Process -Id $WaitPid -ErrorAction SilentlyContinue) { Start-Sleep -Seconds 60 }
    Write-QueueLog "pid $WaitPid finished"
}
if ($TestLog) {
    Write-QueueLog "waiting for the streaming validation ($TestLog)"
    while ($true) {
        $t = if (Test-Path $TestLog) { Get-Content $TestLog -Raw } else { '' }
        if ($t -match 'FAILURES: 0') { break }
        if ($t -match 'FAILURES: [1-9]') { Write-QueueLog 'streaming validation FAILED -> nothing run'; exit 1 }
        Start-Sleep -Seconds 60
    }
    Write-QueueLog 'streaming validation passed'
}
foreach ($s in '1,4,7,9,26,41', '1,4,7,9,26,45') {
    $tag = 'lay46_' + ($s -replace ',', '-')
    $out = Join-Path $root "results\$tag.out"
    $err = Join-Path $root "results\$tag.err"
    Write-QueueLog "start {$s}"
    $env:LAY_STREAM = $sdir
    cmd /c "$exe lay 46 $s 100000000000 > $out 2> $err"
    $code = $LASTEXITCODE
    Write-QueueLog "end {$s} exit=$code : $((Get-Content $out -Raw) -replace '\s+$', '')"
}
Write-QueueLog 'queue done'
