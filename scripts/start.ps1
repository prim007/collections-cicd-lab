$ErrorActionPreference = 'Stop'
$InstallDir = 'C:\CollectionsApi'
$VenvPython = "$InstallDir\venv\Scripts\python.exe"
$StdOut = "$InstallDir\app-stdout.log"
$StdErr = "$InstallDir\app-stderr.log"
$PidFile = "$InstallDir\app.pid"

# Load this environment's database URL at runtime; the secret is not stored in GitHub.
$ParameterName = [Environment]::GetEnvironmentVariable('COLLECTIONS_DB_PARAMETER', 'Machine')
if (-not [string]::IsNullOrWhiteSpace($ParameterName)) {
    $DatabaseUrl = aws ssm get-parameter --name $ParameterName --with-decryption --query 'Parameter.Value' --output text
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($DatabaseUrl)) {
        throw "Could not read database connection parameter: $ParameterName"
    }
    $env:DATABASE_URL = $DatabaseUrl
}

if (-not (Test-Path $VenvPython)) {
    throw "Python virtual environment not found: $VenvPython"
}

$Process = Start-Process -FilePath $VenvPython `
    -ArgumentList '-m uvicorn app.main:app --host 0.0.0.0 --port 8000' `
    -WorkingDirectory $InstallDir `
    -WindowStyle Hidden `
    -RedirectStandardOutput $StdOut `
    -RedirectStandardError $StdErr `
    -PassThru

$Process.Id | Set-Content -Path $PidFile -Force
Write-Host "Collections API started with process ID $($Process.Id)."
