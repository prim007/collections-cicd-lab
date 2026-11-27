$ErrorActionPreference = 'Stop'
$InstallDir = 'C:\CollectionsApi'
$Python = (Get-Command python -ErrorAction Stop).Source

Write-Host "Using Python at $Python"
& $Python -m venv "$InstallDir\venv"
if ($LASTEXITCODE -ne 0) { throw 'Could not create Python virtual environment.' }

$VenvPython = "$InstallDir\venv\Scripts\python.exe"
& $VenvPython -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) { throw 'Could not upgrade pip.' }

& $VenvPython -m pip install -r "$InstallDir\requirements.txt"
if ($LASTEXITCODE -ne 0) { throw 'Could not install application requirements.' }

Write-Host 'Application dependencies installed.'
