# watch-hop-desktop.ps1 - penjaga hop: cek & perbaiki otomatis setelah update desktop.
# Dijalankan oleh Scheduled Task "OpenCode Hop Watch" (login + tiap 10 menit).
param([switch]$CheckOnly)

$ErrorActionPreference = "Continue"
. (Join-Path $PSScriptRoot "hop-common.ps1")

$p = Get-HopPaths
function Log([string]$m) { "$(Get-Date -Format o) $m" | Out-File -FilePath $p.WatchLog -Append -Encoding utf8 }

function Notify([string]$title, [string]$text) {
    if ($CheckOnly) { return }
    try {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        $ni = New-Object System.Windows.Forms.NotifyIcon
        $ni.Icon = [System.Drawing.SystemIcons]::Information
        $ni.BalloonTipTitle = $title
        $ni.BalloonTipText = $text
        $ni.Visible = $true
        $ni.ShowBalloonTip(8000)
        Start-Sleep -Seconds 8
        $ni.Dispose()
    } catch { Log ("notify gagal: " + $_.Exception.Message) }
}

if (Test-Path $p.Flag) { if ($CheckOnly) { "disabled (disabled.flag)" }; exit 0 }
if (-not (Test-Path $p.VersionFile)) { if ($CheckOnly) { "no version file" }; exit 0 }

$v = $p.Version
if (-not (Test-HopVersion $v)) {
    Log "versi $v tidak didukung"
    if ($CheckOnly) { "UNSUPPORTED-VERSION $v"; exit 0 }
    Notify "OpenCode hop" "Versi desktop $v belum didukung patch otomatis. Desktop dibiarkan memakai CLI resmi."
    exit 1
}

$expected = Join-Path $p.InstallDir ("opencode-hop-desktop-" + $v + ".exe")
if (-not (Test-Path $expected)) {
    if ($CheckOnly) { "NEED-BUILD $v"; exit 0 }
    try { $null = Build-PatchedHop -Paths $p -Version $v }
    catch {
        Log ("build gagal: " + $_.Exception.Message)
        Notify "OpenCode hop gagal" "Tidak bisa menyiapkan hop untuk versi $v. Desktop memakai CLI resmi."
        exit 1
    }
}

$expHash = Get-FileSha256 $expected
$resHash = Get-FileSha256 $p.ResCli
$stgHash = if ($p.StagedCli) { Get-FileSha256 $p.StagedCli } else { $null }
$cliOk = ($resHash -and $resHash -eq $expHash)
$stageOk = ($stgHash -and $stgHash -eq $expHash)

if (-not ($cliOk -and $stageOk)) {
    Log "mismatch: resources=$resHash staged=$stgHash expected=$expHash version=$v"
    if ($CheckOnly) { "NEED-REAPPLY version=$v cliOk=$cliOk stageOk=$stageOk"; exit 0 }

    try {
        Backup-HopOriginals -Paths $p
        Stop-HopDesktop
        Install-HopFiles -Paths $p -Patched $expected
        Remove-Item $p.Flag -Force -ErrorAction SilentlyContinue
        Start-HopDesktop -Paths $p
        $h = Wait-HopHealth -Paths $p -Version $v -Seconds 90
        if (-not $h.ok) {
            Log ("health gagal setelah reapply: " + $h.why)
            Restore-HopOfficial -Paths $p
            Notify "OpenCode hop tidak aktif" "Hop tidak kompatibel dengan versi $v. Desktop dikembalikan ke CLI resmi."
            exit 1
        }
        Log ("OK " + $h.why)
        [ordered]@{ time = (Get-Date -Format o); desktop = $v; hopActive = $true; message = $h.why; cliHash = (Get-FileSha256 $p.ResCli); expected = $expHash } |
            ConvertTo-Json | Out-File $p.Status -Encoding utf8
        exit 0
    } catch {
        Log ("reapply gagal: " + $_.Exception.Message)
        Notify "OpenCode hop gagal" "Pemasangan ulang gagal. Desktop dikembalikan ke CLI resmi."
        try { Restore-HopOfficial -Paths $p } catch { Log ("restore gagal: " + $_.Exception.Message) }
        exit 1
    }
}

# Binary sudah hop. Verifikasi service.
$h = Get-HopHealth -Paths $p -Version $v
if (-not $h.ok) {
    Log ("health: " + $h.why)
    if ($CheckOnly) { "UNHEALTHY " + $h.why; exit 0 }
    $proc = Get-Process OpenCode -ErrorAction SilentlyContinue
    if (-not $proc) { Log "desktop tidak berjalan, lewati"; exit 0 }

    Log "restart desktop untuk memuat service hop"
    Stop-HopDesktop
    Start-HopDesktop -Paths $p
    $h = Wait-HopHealth -Paths $p -Version $v -Seconds 90
    if (-not $h.ok) {
        Log ("health tetap gagal: " + $h.why)
        try { Restore-HopOfficial -Paths $p } catch { Log ("restore gagal: " + $_.Exception.Message) }
        Notify "OpenCode hop tidak aktif" "Desktop dikembalikan ke CLI resmi. Jalankan install/reapply setelah hop diperbarui."
        exit 1
    }
}

[ordered]@{ time = (Get-Date -Format o); desktop = $v; hopActive = $h.ok; message = $h.why; cliHash = (Get-FileSha256 $p.ResCli); expected = $expHash } |
    ConvertTo-Json | Out-File $p.Status -Encoding utf8
Log ("OK " + $h.why)

# Pastikan farm pengisi pool akun gratis berjalan (lihat start-hop-farm.ps1).
if (-not $CheckOnly) {
    try {
        $farm = Join-Path $PSScriptRoot "start-hop-farm.ps1"
        if (Test-Path $farm) { & powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $farm | Out-Null }
    } catch { Log ("farm gagal dijalankan: " + $_.Exception.Message) }
}

# Pastikan gateway opencode2api (opencode free unlimited) berjalan.
if (-not $CheckOnly) {
    try {
        $o2a = Join-Path $env:USERPROFILE ".config\\opencode\\opencode2api\\start-o2a.ps1"
        if (Test-Path $o2a) { & powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $o2a | Out-Null }
    } catch { Log ("o2a gagal dijalankan: " + $_.Exception.Message) }
}

if ($CheckOnly) { "HEALTHY " + $h.why }
exit 0
