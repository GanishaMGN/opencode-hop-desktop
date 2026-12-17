# hop-common.ps1 - fungsi bersama untuk installer/penjaga opencode-hop desktop.
# Portable: semua path dihitung dari mesin yang sedang dipakai.

$script:HopPristineVersion = "2.5.1"
$script:HopPristineUrl = "https://github.com/TkgJamuKeliling/opencode-hop/releases/download/v2.5.1/opencode-hop-windows-x64.exe"
$script:HopPristineSha256 = "C22AA2C73D68B2E2E47C5A4F692DA61CF58CCD7013C055383A6B920A3F225E07"
$script:HopPatchNeedle = 'var Ms="2.5.1",UL="hop"'

function Get-HopPaths {
    $install = Join-Path $env:USERPROFILE ".config\opencode\hop-desktop"
    $desktopRoot = Join-Path $env:LOCALAPPDATA "Programs\@opencode-aidesktop"
    $res = Join-Path $desktopRoot "resources"
    $v = $null
    $verFile = Join-Path $res "opencode-cli.version"
    if (Test-Path $verFile) { $v = (Get-Content $verFile -Raw).Trim() }

    $stagedDir = if ($v) { Join-Path $env:APPDATA ("ai.opencode.desktop\cli\" + $v + "-x64") } else { $null }

    return @{
        InstallDir   = $install
        DesktopRoot  = $desktopRoot
        App          = Join-Path $desktopRoot "OpenCode.exe"
        Resources    = $res
        VersionFile  = $verFile
        Version      = $v
        ResCli       = Join-Path $res "opencode-cli.exe"
        StagedDir    = $stagedDir
        StagedCli    = if ($stagedDir) { Join-Path $stagedDir "opencode-cli.exe" } else { $null }
        StateDir     = Join-Path $env:USERPROFILE ".local\state\opencode"
        Service      = Join-Path $env:USERPROFILE ".local\state\opencode\service.json"
        LogFile      = Join-Path $env:USERPROFILE ".local\share\opencode\log\opencode.log"
        BinDir       = Join-Path $install "bin"
        Pristine     = Join-Path $install ("bin\opencode-hop-" + $script:HopPristineVersion + "-pristine.exe")
        OriginalDir  = Join-Path $install "original"
        UserBin      = Join-Path $env:USERPROFILE "bin"
        Flag         = Join-Path $install "disabled.flag"
        Status       = Join-Path $install "status.json"
        WatchLog     = Join-Path $install "watch.log"
    }
}

function Get-FileSha256([string]$Path) {
    try { (Get-FileHash $Path -Algorithm SHA256).Hash } catch { $null }
}

function Test-HopVersion([string]$Version) {
    return ($Version -and $Version.Length -eq 5 -and $Version -match '^\d+\.\d+\.\d+$')
}

function Initialize-HopPristine {
    param([hashtable]$Paths)
    if (Test-Path $Paths.Pristine) {
        $h = Get-FileSha256 $Paths.Pristine
        if ($h -eq $script:HopPristineSha256) { return }
        Remove-Item $Paths.Pristine -Force -ErrorAction SilentlyContinue
    }
    New-Item -ItemType Directory -Force $Paths.BinDir | Out-Null
    $tmp = $Paths.Pristine + ".download"
    Write-Host "Mengunduh opencode-hop $script:HopPristineVersion (sekitar 233 MB)..."
    Invoke-WebRequest -Uri $script:HopPristineUrl -OutFile $tmp -UseBasicParsing
    $h = Get-FileSha256 $tmp
    if ($h -ne $script:HopPristineSha256) {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        throw "SHA256 hop tidak cocok. Download rusak/diubah. Diharapkan $script:HopPristineSha256, dapat $h"
    }
    Move-Item $tmp $Paths.Pristine -Force
}

function Build-PatchedHop {
    param([hashtable]$Paths, [string]$Version)
    if (-not (Test-HopVersion $Version)) { throw "Versi '$Version' tidak didukung (harus x.y.z, 5 karakter)." }
    Initialize-HopPristine -Paths $Paths
    $out = Join-Path $Paths.InstallDir ("opencode-hop-desktop-" + $Version + ".exe")

    Write-Host "Mem-patch hop untuk versi desktop $Version..."
    $bytes = [IO.File]::ReadAllBytes($Paths.Pristine)
    $enc = [Text.Encoding]::GetEncoding(28591)
    $text = $enc.GetString($bytes)
    $idx = $text.IndexOf($script:HopPatchNeedle, [StringComparison]::Ordinal)
    if ($idx -lt 0) { throw "Pola patch hop tidak ditemukan di binary." }
    $replacement = $script:HopPatchNeedle.Replace($script:HopPristineVersion, $Version).Replace('"hop"', '"dev"')
    if ($replacement.Length -ne $script:HopPatchNeedle.Length) { throw "Panjang versi tidak didukung." }
    $repBytes = $enc.GetBytes($replacement)
    [Array]::Copy($repBytes, 0, $bytes, $idx, $repBytes.Length)

    New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
    $tmp = $out + ".new"
    [IO.File]::WriteAllBytes($tmp, $bytes)
    $text = $null
    [GC]::Collect()

    # Kalau hasilnya sama dengan file lama, jangan timpa (hindari file lock
    # saat penjaga lain sedang membaca file).
    if ((Test-Path $out) -and ((Get-FileSha256 $out) -eq (Get-FileSha256 $tmp))) {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        return $out
    }
    for ($i = 0; $i -lt 20; $i++) {
        try {
            Move-Item $tmp $out -Force -ErrorAction Stop
            return $out
        } catch {
            Start-Sleep -Milliseconds 500
        }
    }
    # Upaya terakhir
    Copy-Item $tmp $out -Force
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    return $out
}

function Backup-HopOriginals {
    param([hashtable]$Paths)
    $marker = Join-Path $Paths.OriginalDir "opencode-cli-resources-original.exe"
    if (Test-Path $marker) { return }
    New-Item -ItemType Directory -Force $Paths.OriginalDir | Out-Null
    if (Test-Path $Paths.ResCli) { Copy-Item $Paths.ResCli $marker -Force }
    if (Test-Path $Paths.VersionFile) { Copy-Item $Paths.VersionFile (Join-Path $Paths.OriginalDir "opencode-cli.version.orig") -Force }
    if ($Paths.StagedCli -and (Test-Path $Paths.StagedCli)) {
        Copy-Item $Paths.StagedCli (Join-Path $Paths.OriginalDir "opencode-cli-staged-original.exe") -Force
    }
}

function Install-HopFiles {
    param([hashtable]$Paths, [string]$Patched, [switch]$UpdateUserBin)
    if (-not (Test-Path $Patched)) { throw "Binary patched tidak ditemukan: $Patched" }
    Copy-Item $Patched $Paths.ResCli -Force
    if ($Paths.StagedDir) {
        New-Item -ItemType Directory -Force $Paths.StagedDir | Out-Null
        Copy-Item $Patched $Paths.StagedCli -Force
    }
    if ($UpdateUserBin -and (Test-Path $Paths.UserBin)) {
        $marker = Join-Path $Paths.OriginalDir "bin-opencode-original.exe"
        if (-not (Test-Path $marker) -and (Test-Path (Join-Path $Paths.UserBin "opencode.exe"))) {
            Copy-Item (Join-Path $Paths.UserBin "opencode.exe") $marker -Force
        }
        Copy-Item $Patched (Join-Path $Paths.UserBin "opencode.exe") -Force
    }
    Remove-Item (Join-Path $Paths.StateDir "service.json") -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $Paths.StateDir "service-hop.json") -Force -ErrorAction SilentlyContinue
}

function Disable-HopAutoUpdate {
    param([hashtable]$Paths)
    $yml = Join-Path $Paths.Resources "app-update.yml"
    if (Test-Path $yml) { Rename-Item $yml "app-update.yml.disabled-hop" -Force -ErrorAction SilentlyContinue }
    $pend = Join-Path $env:LOCALAPPDATA "@opencodedesktop-updater\pending"
    if (Test-Path $pend) {
        $held = $pend + ".disabled-hop"
        if (Test-Path $held) { Remove-Item $held -Recurse -Force -ErrorAction SilentlyContinue }
        Move-Item $pend $held -Force -ErrorAction SilentlyContinue
    }
}

function Enable-HopAutoUpdate {
    param([hashtable]$Paths)
    $yml = Join-Path $Paths.Resources "app-update.yml.disabled-hop"
    if (Test-Path $yml) { Rename-Item $yml "app-update.yml" -Force -ErrorAction SilentlyContinue }
}

function Stop-HopDesktop {
    Get-Process OpenCode -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Get-Process opencode-cli -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Get-Process opencode-hop-windows-x64 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 4
}

function Start-HopDesktop {
    param([hashtable]$Paths)
    Start-Process -FilePath $Paths.App
}

function Get-HopHealth {
    param([hashtable]$Paths, [string]$Version)
    if (-not (Test-Path $Paths.Service)) { return @{ ok = $false; why = "service.json belum ada" } }
    try { $s = Get-Content $Paths.Service -Raw | ConvertFrom-Json } catch { return @{ ok = $false; why = "service.json tidak valid" } }
    if ($s.version -ne $Version) { return @{ ok = $false; why = "versi service $($s.version) != $Version" } }
    try {
        $port = ([uri]$s.url).Port
        $pair = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:$($s.password)"))
        $info = Invoke-RestMethod -Uri ("http://127.0.0.1:" + $port + "/api/info") -Headers @{ Authorization = "Basic $pair" } -TimeoutSec 5
        if ($info.version -ne $Version) { return @{ ok = $false; why = "api/info versi $($info.version) != $Version" } }
    } catch {
        return @{ ok = $false; why = "api/info tidak merespons" }
    }
    $channelOk = $false
    try {
        $last = Get-Content $Paths.LogFile -Tail 500 -ErrorAction SilentlyContinue |
                Where-Object { $_ -match 'args=' -and $_ -match 'serve' } | Select-Object -Last 1
        if ($last -match 'channel=dev') { $channelOk = $true }
    } catch {}
    if (-not $channelOk) { return @{ ok = $false; why = "log server bukan channel=dev" } }
    return @{ ok = $true; why = "hop aktif (v$Version, channel=dev)" }
}

function Wait-HopHealth {
    param([hashtable]$Paths, [string]$Version, [int]$Seconds = 90)
    $deadline = (Get-Date).AddSeconds($Seconds)
    $health = @{ ok = $false; why = "belum dicek" }
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        $health = Get-HopHealth -Paths $Paths -Version $Version
        if ($health.ok) { break }
    }
    return $health
}

function Restore-HopOfficial {
    param([hashtable]$Paths)
    New-Item -ItemType File -Path $Paths.Flag -Force | Out-Null
    Stop-HopDesktop
    $resOrig = Join-Path $Paths.OriginalDir "opencode-cli-resources-original.exe"
    if (-not (Test-Path $resOrig)) { throw "Backup CLI resmi tidak ditemukan di $($Paths.OriginalDir)" }
    Copy-Item $resOrig $Paths.ResCli -Force
    $verOrig = Join-Path $Paths.OriginalDir "opencode-cli.version.orig"
    if (Test-Path $verOrig) { Copy-Item $verOrig $Paths.VersionFile -Force }
    $stgOrig = Join-Path $Paths.OriginalDir "opencode-cli-staged-original.exe"
    if ($Paths.StagedCli -and (Test-Path $stgOrig)) {
        New-Item -ItemType Directory -Force $Paths.StagedDir | Out-Null
        Copy-Item $stgOrig $Paths.StagedCli -Force
    }
    $binOrig = Join-Path $Paths.OriginalDir "bin-opencode-original.exe"
    if (Test-Path $binOrig) { Copy-Item $binOrig (Join-Path $Paths.UserBin "opencode.exe") -Force }
    Enable-HopAutoUpdate -Paths $Paths
    Remove-Item (Join-Path $Paths.StateDir "service.json") -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $Paths.StateDir "service-hop.json") -Force -ErrorAction SilentlyContinue
    Start-HopDesktop -Paths $Paths
}
