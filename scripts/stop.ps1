$ErrorActionPreference = 'Continue'
$PidFile = 'C:\CollectionsApi\app.pid'

if (Test-Path $PidFile) {
    $AppPid = Get-Content $PidFile -ErrorAction SilentlyContinue
    if ($AppPid) {
        Stop-Process -Id ([int]$AppPid) -Force -ErrorAction SilentlyContinue
    }
    Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
}

Write-Host 'Previous Collections API process stopped, if one was running.'
