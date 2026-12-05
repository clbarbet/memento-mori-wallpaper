param(
    [string]$InstallDir = (Join-Path $env:USERPROFILE "MementoMori"),
    [ValidateSet("Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday")]
    [string]$DayOfWeek = "Monday",
    [string]$At = "00:00",
    [string]$TaskName = "MementoMoriWallpaper"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null

Copy-Item (Join-Path $PSScriptRoot "update-wallpaper.ps1") $InstallDir -Force
Copy-Item (Join-Path $PSScriptRoot "run-hidden.vbs") $InstallDir -Force

$cfgDest = Join-Path $InstallDir "config.json"
if (-not (Test-Path $cfgDest)) {
    Copy-Item (Join-Path $PSScriptRoot "config.example.json") $cfgDest
    Write-Output "Created $cfgDest - edit birthDate and expectedYears to match yours."
}

$vbsPath = Join-Path $InstallDir "run-hidden.vbs"
$action = New-ScheduledTaskAction -Execute "wscript.exe" -Argument "`"$vbsPath`""
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $DayOfWeek -At $At
$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description "Updates the Memento Mori weekly life-grid wallpaper every $DayOfWeek at $At (catches up if missed)." `
    -Force | Out-Null

# Run once right away
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $InstallDir "update-wallpaper.ps1")

Write-Output "Installed scheduled task '$TaskName' ($DayOfWeek at $At, catch-up enabled)."
