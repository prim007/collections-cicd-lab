
$ErrorActionPreference = 'Stop'

$InstallDir = 'C:\CollectionsApi'
$VenvPython = "$InstallDir\venv\Scripts\python.exe"

$StdIn = "$InstallDir\app-stdin.log"
$StdOut = "$InstallDir\app-stdout.log"
$StdErr = "$InstallDir\app-stderr.log"
$PidFile = "$InstallDir\app.pid"

# Read the database URL from Parameter Store if configured.
$ParameterName = [Environment]::GetEnvironmentVariable(
    'COLLECTIONS_DB_PARAMETER',
    'Machine'
)

if (-not [string]::IsNullOrWhiteSpace($ParameterName)) {
    $DatabaseUrl = aws ssm get-parameter `
        --name $ParameterName `
        --with-decryption `
        --query 'Parameter.Value' `
        --output text

    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace($DatabaseUrl)) {
        throw "Could not read database parameter."
    }

    $env:DATABASE_URL = $DatabaseUrl
}

# Make sure the Python environment exists.
if (-not (Test-Path $VenvPython)) {
    throw "Python environment not found: $VenvPython"
}

# Create an empty input file so Python does not inherit
# the CodeDeploy script's input stream.
if (-not (Test-Path $StdIn)) {
    New-Item -Path $StdIn -ItemType File -Force |
        Out-Null
}

# Start FastAPI as a separate background process.
$Process = Start-Process -FilePath $VenvPython `
    -ArgumentList '-m uvicorn app.main:app --host 0.0.0.0 --port 8000' `
    -WorkingDirectory $InstallDir `
    -WindowStyle Hidden `
    -RedirectStandardInput $StdIn `
    -RedirectStandardOutput $StdOut `
    -RedirectStandardError $StdErr `
    -PassThru

# Save the process ID before releasing the process handle.
$StartedPid = $Process.Id
$Process.Dispose()

Set-Content -Path $PidFile -Value $StartedPid -Force

# Give Python a moment to initialise.
Start-Sleep -Seconds 2

# Confirm that Python did not immediately exit.
if (-not (Get-Process -Id $StartedPid -ErrorAction SilentlyContinue)) {
    $Details = Get-Content $StdErr -Tail 20 `
        -ErrorAction SilentlyContinue

    throw "FastAPI stopped during startup. $Details"
}

exit 0
