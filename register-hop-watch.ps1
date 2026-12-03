# register-hop-watch.ps1 - daftarkan penjaga hop ke Task Scheduler.
# Jalankan: powershell -ExecutionPolicy Bypass -File .\register-hop-watch.ps1
# Hapus  : powershell -ExecutionPolicy Bypass -File .\register-hop-watch.ps1 -Unregister
param([switch]$Unregister)

$ErrorActionPreference = "Stop"
$watch = Join-Path $PSScriptRoot "watch-hop-desktop.ps1"
$taskName = "OpenCode Hop Watch"

if ($Unregister) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Output "Task '$taskName' dihapus."
    exit 0
}
if (-not (Test-Path $watch)) { throw "watch-hop-desktop.ps1 tidak ditemukan di $PSScriptRoot" }

$action = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$watch`""
$tLogon = New-ScheduledTaskTrigger -AtLogOn -User ("$env:USERDOMAIN\$env:USERNAME")
$tLoop = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(2) `
    -RepetitionInterval (New-TimeSpan -Minutes 10) `
    -RepetitionDuration (New-TimeSpan -Days 3650)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -Hidden `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
$principal = New-ScheduledTaskPrincipal -UserId ("$env:USERDOMAIN\$env:USERNAME") `
    -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger @($tLogon, $tLoop) `
    -Settings $settings -Principal $principal -Force | Out-Null
Write-Output "Task '$taskName' terdaftar (saat login + tiap 10 menit)."
