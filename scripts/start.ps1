$ErrorActionPreference = 'Stop'

$InstallDir = 'C:\CollectionsApi'
$VenvPython = Join-Path $InstallDir 'venv\Scripts\python.exe'
$TaskName = 'CollectionsApi-RunApi'
$PidFile = Join-Path $InstallDir 'app.pid'
$StdOut = Join-Path $InstallDir 'app-stdout.log'
$StdErr = Join-Path $InstallDir 'app-stderr.log'

if (-not (Test-Path $VenvPython)) {
    throw "Python virtual environment not found: $VenvPython"
}

# This lab currently has no database configured. Keep the API startup independent
# of Parameter Store until an RDS/database environment is added.

# Stop and remove the previous scheduled task, if present.
$ExistingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($ExistingTask) {
    Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
}

# Remove only a previous Collections API process using this virtual environment.
$OldProcesses = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -ieq 'python.exe' -and
    $_.ExecutablePath -ieq $VenvPython -and
    $_.CommandLine -match 'uvicorn\s+app\.main:app'
}
foreach ($OldProcess in $OldProcesses) {
    Stop-Process -Id $OldProcess.ProcessId -Force -ErrorAction SilentlyContinue
}
Remove-Item $PidFile -Force -ErrorAction SilentlyContinue

# Task Scheduler runs Python directly. This avoids a nested PowerShell process
# and keeps the long-running API process outside the CodeDeploy hook process.
$Action = New-ScheduledTaskAction `
    -Execute $VenvPython `
    -Argument '-u -m uvicorn app.main:app --host 0.0.0.0 --port 8000' `
    -WorkingDirectory $InstallDir

$Principal = New-ScheduledTaskPrincipal `
    -UserId 'SYSTEM' `
    -LogonType ServiceAccount `
    -RunLevel Highest

$Settings = New-ScheduledTaskSettingsSet `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -MultipleInstances IgnoreNew `
    -StartWhenAvailable `
    -DisallowStartIfOnBatteries:$false `
    -StopIfGoingOnBatteries:$false

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $Action `
    -Principal $Principal `
    -Settings $Settings `
    -Description 'Runs the Collections FastAPI application directly under Python.' `
    -Force | Out-Null

Start-ScheduledTask -TaskName $TaskName

# Wait up to 60 seconds for FastAPI to become healthy.
$Deadline = (Get-Date).AddSeconds(60)
$Healthy = $false
while ((Get-Date) -lt $Deadline) {
    try {
        $Health = Invoke-RestMethod -Uri 'http://127.0.0.1:8000/health' -TimeoutSec 3
        if ($Health.status -eq 'ok') {
            $Healthy = $true
            break
        }
    }
    catch {
        Start-Sleep -Seconds 2
    }
}

if (-not $Healthy) {
    $TaskInfo = Get-ScheduledTaskInfo -TaskName $TaskName -ErrorAction SilentlyContinue
    $TaskState = (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue).State
    $RecentTaskEvents = Get-WinEvent -FilterHashtable @{
        LogName = 'Microsoft-Windows-TaskScheduler/Operational'
        StartTime = (Get-Date).AddMinutes(-10)
    } -ErrorAction SilentlyContinue | Select-Object -First 10 TimeCreated, Id, Message | Out-String
    throw "FastAPI did not become healthy within 60 seconds. Task state: $TaskState. Last task result: $($TaskInfo.LastTaskResult). Recent Task Scheduler events: $RecentTaskEvents"
}

# Record the actual Python/Uvicorn process ID for ApplicationStop.
$ApiProcess = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -ieq 'python.exe' -and
    $_.ExecutablePath -ieq $VenvPython -and
    $_.CommandLine -match 'uvicorn\s+app\.main:app'
} | Select-Object -First 1

if ($ApiProcess) {
    Set-Content -Path $PidFile -Value $ApiProcess.ProcessId -Force
}

Write-Output 'Collections API is healthy on http://127.0.0.1:8000/health.'
exit 0
