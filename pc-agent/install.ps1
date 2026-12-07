# on/off PC Agent installer
# Generates a unique topic and auth token, registers a Scheduled Task to run on startup.

$ErrorActionPreference = "Stop"

function New-RandomString([int]$len) {
    $bytes = New-Object byte[] $len
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return ([BitConverter]::ToString($bytes) -replace '-', '').ToLower().Substring(0, $len)
}

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $here "config.json"

if (-not (Test-Path $configPath)) {
    $topic = "onoff-" + (New-RandomString 20)
    $token = New-RandomString 48
    @{ topic = $topic; auth_token = $token } | ConvertTo-Json | Set-Content -Path $configPath -Encoding UTF8
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " on/off agent installed." -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host " Copy these two values into the iPhone app Settings:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "   Topic:      $topic"
    Write-Host "   Auth token: $token"
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
} else {
    Write-Host "Existing config.json found, keeping it." -ForegroundColor Green
    $cfg = Get-Content $configPath -Raw | ConvertFrom-Json
    Write-Host ""
    Write-Host "   Topic:      $($cfg.topic)"
    Write-Host "   Auth token: $($cfg.auth_token)"
    Write-Host ""
}

$python = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $python) { $python = (Get-Command py -ErrorAction SilentlyContinue).Source }
if (-not $python) {
    Write-Error "Python is not installed. Install Python 3 from python.org and rerun this script."
    exit 1
}

$agent = Join-Path $here "agent.py"
$taskName = "OnOffAgent"

$action = New-ScheduledTaskAction -Execute $python -Argument "`"$agent`"" -WorkingDirectory $here
$trigger = New-ScheduledTaskTrigger -AtLogOn
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)

Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings | Out-Null
Start-ScheduledTask -TaskName $taskName

Write-Host "Scheduled task '$taskName' created and started." -ForegroundColor Green
Write-Host "Agent is now running and will auto-start on login."
