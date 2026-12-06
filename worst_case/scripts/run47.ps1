param([int]$WaitPid = 0, [int]$T0 = 407)
# N = 47, step 1: exhaustive branch-and-bound over all gap tables at threshold T0 (407 = best input value
# found for the N = 46 optima extended to N = 47). Output: results\bb_N47.txt; progress in results\run47.log.
# The surviving candidates are certified afterwards with the layered DP (shellwc_big lay / layr).
$root = Split-Path -Parent $PSScriptRoot
$res = Join-Path $root 'results'
$log = Join-Path $res 'run47.log'
function Write-Log($m) { $line = "{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $m; Add-Content -Encoding ascii -Path $log -Value $line; $line }
if ($WaitPid) {
    $p = Get-Process -Id $WaitPid -ErrorAction SilentlyContinue
    if ($p) { Write-Log "waiting for pid $WaitPid"; $p.WaitForExit() }
}
Write-Log "seqsearch 47 --T0 $T0 started"
$t = Get-Date
$proc = Start-Process -FilePath (Join-Path $root 'bin\seqsearch.exe') `
    -ArgumentList '47', '--T0', "$T0", '--quiet', '--out', (Join-Path $res 'bb_N47.txt') `
    -NoNewWindow -PassThru `
    -RedirectStandardOutput (Join-Path $res 'bb_N47.out') -RedirectStandardError (Join-Path $res 'bb_N47.err')
$null = $proc.Handle
$proc.PriorityClass = 'BelowNormal'
$peak = 0
while (-not $proc.HasExited) {
    Start-Sleep -Seconds 30
    try { $proc.Refresh(); if ($proc.PeakWorkingSet64 -gt $peak) { $peak = $proc.PeakWorkingSet64 } } catch {}
}
Write-Log ("seqsearch finished: exit {0}, {1:N0} s, peak working set {2:N1} GB" -f $proc.ExitCode, ((Get-Date) - $t).TotalSeconds, ($peak / 1GB))
