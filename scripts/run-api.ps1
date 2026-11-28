$ErrorActionPreference = 'Stop'

$InstallDir = 'C:\CollectionsApi'
$VenvPython = Join-Path $InstallDir 'venv\Scripts\python.exe'
$StdOut = Join-Path $InstallDir 'app-stdout.log'
$StdErr = Join-Path $InstallDir 'app-stderr.log'
$PidFile = Join-Path $InstallDir 'app.pid'

if (-not (Test-Path $VenvPython)) {
    throw "Python virtual environment not found: $VenvPython"
}

# If configured, load the database URL at runtime. No secret is stored in GitHub.
$ParameterName = [Environment]::GetEnvironmentVariable('COLLECTIONS_DB_PARAMETER', 'Machine')
if (-not [string]::IsNullOrWhiteSpace($ParameterName)) {
    $AwsCommand = Get-Command aws -ErrorAction Stop
    $DatabaseUrl = & $AwsCommand.Source ssm get-parameter `
        --name $ParameterName `
        --with-decryption `
        --query 'Parameter.Value' `
        --output text

    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($DatabaseUrl)) {
        throw 'Could not read the database connection parameter from AWS Systems Manager Parameter Store.'
    }

    $env:DATABASE_URL = $DatabaseUrl
}

Set-Location $InstallDir
$env:PYTHONUNBUFFERED = '1'

# This PowerShell process is started by Task Scheduler, separately from CodeDeploy.
# Save its PID so stop.ps1 can stop this process and its Python child process.
$PowerShellPid = $PID
Set-Content -Path $PidFile -Value $PowerShellPid -Force

"[$(Get-Date -Format o)] Starting Collections API (Python PID is managed as a child process)." |
    Out-File -FilePath $StdOut -Append -Encoding utf8

# Run Uvicorn in the foreground of the scheduled task. Its output is written to files.
& $VenvPython -m uvicorn app.main:app --host 0.0.0.0 --port 8000 1>> $StdOut 2>> $StdErr
$PythonExitCode = $LASTEXITCODE

"[$(Get-Date -Format o)] Uvicorn exited with code $PythonExitCode." |
    Out-File -FilePath $StdErr -Append -Encoding utf8

exit $PythonExitCode
