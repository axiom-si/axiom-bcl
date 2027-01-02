# Runs an executable under a strict memory guard.
#
# Usage:
#   powershell -File .\run-memory-guard.ps1 -Exe .\bin\MnistUmapPlot.exe `
#              -Args "G:/axiom-lang/bcl/data/mnist_dataset","G:/axiom-lang/bcl/docs/mnist_umap_3d.svg" `
#              [-LimitMb 72000] [-PollMs 500]
#
# The child process is polled every -PollMs milliseconds; the moment its
# private working set exceeds -LimitMb (default 72000 MB = 72 GB) it is killed
# immediately so the operating system never becomes unresponsive.

param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [string[]]$Args = @(),
    [int]$LimitMb = 72000,
    [int]$PollMs = 500
)

$ErrorActionPreference = "Stop"
$limitBytes = [int64]$LimitMb * 1MB

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = (Resolve-Path $Exe).Path
if ($Args.Count -gt 0) {
    $psi.Arguments = (($Args | ForEach-Object { '"' + ($_ -replace '"', '\"') + '"' }) -join " ")
}
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.CreateNoWindow = $true

$proc = [System.Diagnostics.Process]::Start($psi)
Write-Host ("[memory-guard] started pid=" + $proc.Id + " limit=" + $LimitMb + " MB (physical working set)")

$peakMb = 0.0
$killed = $false

$outTask = $proc.StandardOutput.ReadToEndAsync()
$errTask = $proc.StandardError.ReadToEndAsync()

while (-not $proc.HasExited) {
    try {
        $proc.Refresh()
        $mb = [math]::Round($proc.WorkingSet64 / 1MB, 1)
        if ($mb -gt $peakMb) { $peakMb = $mb }
        Write-Host ("[memory-guard] pid=" + $proc.Id + " mem=" + $mb + " MB (peak " + $peakMb + " MB)")
        if ($proc.WorkingSet64 -gt $limitBytes) {
            Write-Host ("[memory-guard] LIMIT EXCEEDED (" + $mb + " MB > " + $LimitMb + " MB), killing process")
            try { $proc.Kill($true) } catch { $proc.Kill() }
            $killed = $true
            break
        }
    } catch {
        # process may have exited between the HasExited check and Refresh
    }
    Start-Sleep -Milliseconds $PollMs
}

if (-not $killed) { $proc.WaitForExit() }
$stdout = $outTask.Result
$stderr = $errTask.Result

if ($stdout.Trim().Length -gt 0) { Write-Host $stdout }
if ($stderr.Trim().Length -gt 0) { Write-Host $stderr }

Write-Host ("[memory-guard] finished killed=" + $killed + " exit=" + $proc.ExitCode + " peak_mem=" + $peakMb + " MB")
if ($killed) { exit 3 }
exit $proc.ExitCode
