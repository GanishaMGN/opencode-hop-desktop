# uninstall.ps1 - lepas hop, kembalikan CLI resmi, hapus penjaga.
#   powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
#   powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 -RemoveFiles
param([switch]$RemoveFiles)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "hop-common.ps1")
$p = Get-HopPaths

Write-Host "Menghapus penjaga..."
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "register-hop-watch.ps1") -Unregister | Out-Host

Write-Host "Mengembalikan CLI resmi..."
try { Restore-HopOfficial -Paths $p } catch { Write-Warning $_.Exception.Message }

if ($RemoveFiles -and (Test-Path $p.InstallDir)) {
    Start-Sleep -Seconds 2
    Remove-Item $p.InstallDir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Folder $($p.InstallDir) dihapus."
} else {
    Write-Host "File & log tetap di $($p.InstallDir) (hapus manual kalau perlu)."
}
Write-Host "Selesai." -ForegroundColor Green
