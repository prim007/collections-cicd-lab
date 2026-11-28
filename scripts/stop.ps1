$ErrorActionPreference = 'Continue'

$InstallDir = 'C:\CollectionsApi'
$PidFile = Join-Path $InstallDir 'app.pid'
$TaskName = 'CollectionsApi-RunApi'
$TaskKill = Join-Path $env:SystemRoot 'System32\taskkill.exe'

# Stop the scheduled task first, if it is registered and running.
$Task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($Task) {
    Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
}

# Also terminate the task's PowerShell process tree to ensure Uvicorn is stopped.
if (Test-Path $PidFile) {
    $RunnerPid = Get-Content $PidFile -ErrorAction SilentlyContinue
    if ($RunnerPid -match '^\d+$') {
        & $TaskKill /PID ([int]$RunnerPid) /T /F 2>$null | Out-Null
    }
    Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
}

Write-Output 'Previous Collections API scheduled task stopped, if one was running.'
