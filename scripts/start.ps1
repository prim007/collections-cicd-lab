$ErrorActionPreference = 'Stop'

$InstallDir = 'C:\CollectionsApi'
$HelperScript = Join-Path $InstallDir 'scripts\run-api.ps1'
$PidFile = Join-Path $InstallDir 'app.pid'
$TaskName = 'CollectionsApi-RunApi'
$PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

if (-not (Test-Path $HelperScript)) {
    throw "Application runner script not found: $HelperScript"
}

# Create a task that runs as Windows SYSTEM, independent of the CodeDeploy hook process.
$ActionArguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $HelperScript + '"'
$Action = New-ScheduledTaskAction `
    -Execute $PowerShellExe `
    -Argument $ActionArguments `
    -WorkingDirectory $InstallDir

$Principal = New-ScheduledTaskPrincipal `
    -UserId 'SYSTEM' `
    -LogonType ServiceAccount `
    -RunLevel Highest

$Settings = New-ScheduledTaskSettingsSet `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -MultipleInstances IgnoreNew `
    -StartWhenAvailable

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $Action `
    -Principal $Principal `
    -Settings $Settings `
    -Description 'Runs the Collections FastAPI application independently of AWS CodeDeploy.' `
    -Force | Out-Null

Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 3

if (-not (Test-Path $PidFile)) {
    throw "Scheduled task did not create the application PID file. Check Task Scheduler history and C:\CollectionsApi\app-stderr.log."
}

$RunnerPid = Get-Content $PidFile -ErrorAction Stop
if ($RunnerPid -notmatch '^\d+$' -or -not (Get-Process -Id ([int]$RunnerPid) -ErrorAction SilentlyContinue)) {
    $Details = Get-Content (Join-Path $InstallDir 'app-stderr.log') -Tail 20 -ErrorAction SilentlyContinue
    throw "Collections API runner did not remain running. $Details"
}

exit 0
