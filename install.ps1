# install.ps1 - pasang opencode-hop ke OpenCode Desktop (Windows).
# Contoh:
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes            # tanpa konfirmasi
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -KeepAutoUpdate # biarkan update otomatis
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -UpdateUserBin  # ikut ganti ~/bin/opencode.exe
param(
    [switch]$Yes,
    [switch]$KeepAutoUpdate,
    [switch]$UpdateUserBin,
    [switch]$NoRestart
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "hop-common.ps1")

$p = Get-HopPaths
if (-not (Test-Path $p.VersionFile)) {
    throw "OpenCode Desktop tidak ditemukan di $($p.DesktopRoot). Install OpenCode Desktop dulu."
}
if (-not (Test-Path $p.ResCli)) {
    throw "CLI desktop tidak ditemukan: $($p.ResCli)"
}
$v = $p.Version
if (-not (Test-HopVersion $v)) {
    throw "Versi desktop '$v' tidak didukung patch otomatis (harus x.y.z, 5 karakter)."
}

New-Item -ItemType Directory -Force $p.InstallDir | Out-Null
Start-Transcript -Path (Join-Path $p.InstallDir "install.log") -Append | Out-Null

Write-Host ""
Write-Host "OpenCode hop - installer desktop" -ForegroundColor Cyan
Write-Host "  Desktop : $($p.DesktopRoot)"
Write-Host "  Versi   : $v"
Write-Host "  Tujuan  : $($p.InstallDir)"
Write-Host ""

if (-not $Yes) {
    $a = Read-Host "Desktop akan ditutup sementara saat pemasangan. Lanjut? (y/N)"
    if ($a -notmatch '^[yY]') { Write-Host "Dibatalkan."; Stop-Transcript | Out-Null; exit 0 }
}

New-Item -ItemType Directory -Force $p.InstallDir | Out-Null
Get-ChildItem $PSScriptRoot -Filter *.ps1 | Copy-Item -Destination $p.InstallDir -Force
foreach ($doc in @("README.md", "BACA-INI.md", "LICENSE")) {
    $src = Join-Path $PSScriptRoot $doc
    if (Test-Path $src) { Copy-Item $src (Join-Path $p.InstallDir $doc) -Force }
}
$p = Get-HopPaths

# Daftarkan penjaga lebih dulu: kalau installer terhenti karena desktop restart,
# penjaga tetap aktif dan akan menyelesaikan/memperbaiki pemasangan.
$reg = Join-Path $p.InstallDir "register-hop-watch.ps1"
if (Test-Path $reg) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $reg | Out-Host
}

try {
    $patched = Build-PatchedHop -Paths $p -Version $v

    Write-Host "Menyiapkan backup CLI resmi..."
    Backup-HopOriginals -Paths $p

    Write-Host "Menghentikan OpenCode Desktop..."
    Stop-HopDesktop

    Write-Host "Memasang hop..."
    Install-HopFiles -Paths $p -Patched $patched -UpdateUserBin:$UpdateUserBin
    if (-not $KeepAutoUpdate) { Disable-HopAutoUpdate -Paths $p }
    Remove-Item $p.Flag -Force -ErrorAction SilentlyContinue

    if (-not $NoRestart) {
        Write-Host "Menjalankan desktop..."
        Start-HopDesktop -Paths $p
        $h = Wait-HopHealth -Paths $p -Version $v -Seconds 90
        if (-not $h.ok) {
            Write-Warning "Hop belum sehat: $($h.why)"
            Write-Warning "Mengembalikan ke CLI resmi agar desktop tetap bisa dipakai..."
            Restore-HopOfficial -Paths $p
            throw "Pemasangan hop gagal diverifikasi. Desktop sudah dikembalikan ke versi resmi."
        }
        Write-Host "OK: $($h.why)" -ForegroundColor Green
    }

    Write-Host ""
    Write-Host "Selesai. Status: $($p.Status)" -ForegroundColor Green
    Write-Host "Cek manual   : powershell -NoProfile -ExecutionPolicy Bypass -File `"$($p.InstallDir)\watch-hop-desktop.ps1`" -CheckOnly"
    Stop-Transcript | Out-Null
} catch {
    Write-Error $_.Exception.Message
    try { Stop-Transcript | Out-Null } catch {}
    exit 1
}
