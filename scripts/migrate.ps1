$ErrorActionPreference = 'Stop'
$InstallDir = 'C:\CollectionsApi'

# Set this machine-level environment variable separately on each environment:
# DEV:     /collections/dev/database-url
# UAT:     /collections/uat/database-url
# STAGING: /collections/staging/database-url
# PROD:    /collections/prod/database-url
$ParameterName = [Environment]::GetEnvironmentVariable('COLLECTIONS_DB_PARAMETER', 'Machine')

if ([string]::IsNullOrWhiteSpace($ParameterName)) {
    Write-Host 'COLLECTIONS_DB_PARAMETER is not set. Skipping database migration for this app-only lab.'
    exit 0
}

$DatabaseUrl = aws ssm get-parameter --name $ParameterName --with-decryption --query 'Parameter.Value' --output text
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($DatabaseUrl)) {
    throw "Could not read database connection parameter: $ParameterName"
}

$env:DATABASE_URL = $DatabaseUrl
$VenvPython = "$InstallDir\venv\Scripts\python.exe"
& $VenvPython -m alembic -c "$InstallDir\alembic.ini" upgrade head
if ($LASTEXITCODE -ne 0) {
    throw 'Alembic database migration failed. The deployment must stop.'
}

Write-Host 'Database migrations completed.'
