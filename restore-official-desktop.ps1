# restore-official-desktop.ps1 - kembalikan OpenCode Desktop ke CLI resmi.
# Penjaga hop dimatikan (disabled.flag) dan update otomatis diaktifkan kembali.
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "hop-common.ps1")

$p = Get-HopPaths
Write-Host "Mengembalikan CLI resmi..."
try {
    Restore-HopOfficial -Paths $p
    Write-Host "OK: desktop kembali ke CLI resmi. Update otomatis aktif." -ForegroundColor Green
} catch {
    Write-Warning $_.Exception.Message
    Write-Warning "Kalau backup tidak ada, install ulang OpenCode Desktop dari situs resmi."
    exit 1
}
