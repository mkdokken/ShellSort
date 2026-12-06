# N = 47 certification queue: exact layered DP (bin\shellwc_big.exe, streamed) for each given gap table,
# one after the other at below-normal priority. Compact F-set offsets (src/layered.h, layoff_t) are switched
# on automatically for tables with more than 2^27 F-sets, which brings {1,4,7,9,26,42}-type tables from
# 112-148 GB down to under 32 GB.
#
#   powershell -File scripts\run47_cert.ps1 -Seqs '1,4,7,9,26,46' [-WaitPid <pid>]     # one table
#   & scripts\run47_cert.ps1 -Seqs '1,4,7,9,26,46','1,4,7,9,26' [-WaitPid <pid>]      # several (from PowerShell)
#
# Run as above for N = 47 on 2026-12-05 (Core i9-9900, 16 threads, 64 GB): {1,4,7,9,26,46} = 405 in 22,422 s,
# 46 GB (9.3e9 F-sets, largest level 3.0e10 states). The other 26 survivors of the search were excluded by inputs
# costing 407 or more (results/attack47.txt, strong.json), so no further table had to be run.
#
# Waits for process WaitPid (the branch-and-bound, or an earlier queue) to exit, then runs each table.
# Output: results\lay47_<gaps>.out (value) and .err (plan and per-level progress); results\queue47.log.
param([string[]]$Seqs, [int]$WaitPid = 0)
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$exe = Join-Path $root 'bin\shellwc_big.exe'         # build.ps1: -DLAYERED_MAX_BYTES=200e9
$sdir = Join-Path $root 'stream_tmp'
$log = Join-Path $root 'results\queue47.log'
New-Item -ItemType Directory -Force $sdir | Out-Null
(Get-Process -Id $PID).PriorityClass = 'BelowNormal'  # inherited by the DP processes
function Write-QueueLog($m) { $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"; Add-Content -Encoding ascii -Path $log -Value $line; $line }

if ($WaitPid -gt 0) {
    Write-QueueLog "waiting for pid $WaitPid"
    while (Get-Process -Id $WaitPid -ErrorAction SilentlyContinue) { Start-Sleep -Seconds 30 }
    Write-QueueLog "pid $WaitPid finished"
}
foreach ($s in $Seqs) {
    $tag = 'lay47_' + ($s -replace ',', '-')
    $out = Join-Path $root "results\$tag.out"
    $err = Join-Path $root "results\$tag.err"
    Write-QueueLog "start {$s}"
    $t = Get-Date
    $env:LAY_STREAM = $sdir
    cmd /c "$exe lay 47 $s 100000000000 > $out 2> $err"
    $code = $LASTEXITCODE
    Write-QueueLog ("end {{{0}}} exit={1} {2:N0} s : {3}" -f $s, $code, ((Get-Date) - $t).TotalSeconds, ((Get-Content $out -Raw) -replace '\s+$', ''))
}
Write-QueueLog 'queue done'
