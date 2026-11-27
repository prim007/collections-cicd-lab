$ErrorActionPreference = 'Stop'
$HealthUrl = 'http://127.0.0.1:8000/health'
$Succeeded = $false

for ($Attempt = 1; $Attempt -le 20; $Attempt++) {
    try {
        $Response = Invoke-RestMethod -Uri $HealthUrl -Method Get -TimeoutSec 5
        if ($Response.status -eq 'ok') {
            Write-Host "Health check passed. Version: $($Response.version)"
            $Succeeded = $true
            break
        }
    }
    catch {
        Write-Host "Health check attempt $Attempt did not pass yet."
    }
    Start-Sleep -Seconds 3
}

if (-not $Succeeded) {
    throw 'Collections API did not become healthy. CodeDeploy should mark this deployment as failed.'
}
