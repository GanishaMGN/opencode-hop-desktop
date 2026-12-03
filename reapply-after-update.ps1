# reapply-after-update.ps1 - pasang ulang hop setelah desktop update (manual).
# Biasanya tidak perlu: penjaga otomatis sudah menangani ini.
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "hop-common.ps1")

$p = Get-HopPaths
$v = $p.Version
if (-not (Test-HopVersion $v)) { throw "Versi desktop '$v' tidak didukung patch otomatis (harus x.y.z, 5 karakter)." }

Write-Host "Memasang ulang hop untuk desktop versi $v..."
$patched = Build-PatchedHop -Paths $p -Version $v
Backup-HopOriginals -Paths $p
Stop-HopDesktop
Install-HopFiles -Paths $p -Patched $patched
Remove-Item $p.Flag -Force -ErrorAction SilentlyContinue
Start-HopDesktop -Paths $p
$h = Wait-HopHealth -Paths $p -Version $v -Seconds 90
if (-not $h.ok) {
    Write-Warning "Hop belum sehat: $($h.why). Mengembalikan ke CLI resmi..."
    Restore-HopOfficial -Paths $p
    throw "Reapply gagal diverifikasi."
}
Write-Host "OK: $($h.why)" -ForegroundColor Green
