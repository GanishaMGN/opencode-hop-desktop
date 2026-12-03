# enable-updates.ps1 - aktifkan lagi update otomatis desktop.
# Penjaga hop akan memasang ulang hop setelah update dan membatalkan kalau tidak kompatibel.
. (Join-Path $PSScriptRoot "hop-common.ps1")
$p = Get-HopPaths
Enable-HopAutoUpdate -Paths $p
Write-Output "Update otomatis diaktifkan. Tutup & buka desktop agar berlaku."
