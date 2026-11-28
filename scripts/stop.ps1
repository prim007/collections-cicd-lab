$ErrorActionPreference = 'Continue'

$InstallDir = 'C:\CollectionsApi'
$VenvPython = Join-Path $InstallDir 'venv\Scripts\python.exe'
$TaskName = 'CollectionsApi-RunApi'
$PidFile = Join-Path $InstallDir 'app.pid'

# Stop the scheduled task if it exists.
$Task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($Task) {
    Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
}

# Stop only the Collections API Python process, not other Python applications.
$ApiProcesses = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -ieq 'python.exe' -and
    $_.ExecutablePath -ieq $VenvPython -and
    $_.CommandLine -match 'uvicorn\s+app\.main:app'
}
foreach ($ApiProcess in $ApiProcesses) {
    Stop-Process -Id $ApiProcess.ProcessId -Force -ErrorAction SilentlyContinue
}

Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
Write-Output 'Previous Collections API task and process stopped, if present.'
