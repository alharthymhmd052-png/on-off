$ErrorActionPreference = "SilentlyContinue"
Unregister-ScheduledTask -TaskName "OnOffAgent" -Confirm:$false
Write-Host "on/off agent removed." -ForegroundColor Green
