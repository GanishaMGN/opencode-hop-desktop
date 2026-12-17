# start-hop-farm.ps1 - pastikan farm opencode-hop berjalan (pengisi pool akun gratis).
# Idempotent: tidak melakukan apa pun kalau farm sudah jalan.
$ErrorActionPreference = "Continue"
$install = Join-Path $env:USERPROFILE ".config\opencode\hop-desktop"
$log = Join-Path $install "farm.log"
$exe = Join-Path $env:USERPROFILE "bin\opencode-hop.exe"
$pool = Join-Path $env:USERPROFILE ".config\opencode\tjk-pool.txt"
$reg = Join-Path $env:USERPROFILE ".opencode-registrar"

function Log([string]$m) { "$(Get-Date -Format o) $m" | Out-File -FilePath $log -Append -Encoding utf8 }

if (Test-Path (Join-Path $install "disabled.flag")) { Log "disabled.flag ada, farm dilewati"; exit 0 }
if (-not (Test-Path $exe)) { Log "opencode-hop.exe tidak ada"; exit 1 }

# Hop membaca pool lewat %HOME%; di Windows HOME sering kosong sehingga path menjadi
# C:\.config\opencode\tjk-pool.txt. Buat junction ke folder config asli + set env user.
try {
    $alt = "C:\.config\opencode"
    if (-not (Test-Path $alt)) {
        New-Item -ItemType Directory -Force "C:\.config" | Out-Null
        $q = [char]34
        & cmd /c ("mklink /J " + $q + $alt + $q + " " + $q + (Join-Path $env:USERPROFILE ".config\opencode") + $q) | Out-Null
        Log "junction C:\.config\opencode dibuat"
    }
} catch { Log ("junction gagal: " + $_.Exception.Message) }

if ([string]::IsNullOrEmpty([Environment]::GetEnvironmentVariable("OPENCODE_TJK_POOL", "User"))) {
    try { [Environment]::SetEnvironmentVariable("OPENCODE_TJK_POOL", $pool, "User") } catch { Log ("set env gagal: " + $_.Exception.Message) }
}

# Farm butuh Playwright di folder registrar (script mencari node_modules relatif ke run_headless.js).
$pw = Join-Path $reg "node_modules\playwright"
if (-not (Test-Path $pw)) {
    Log "Playwright belum ada, memasang..."
    Push-Location $reg
    try { & npm install playwright --no-audit --no-fund *>> $log } catch { Log ("npm gagal: " + $_.Exception.Message) }
    Pop-Location
}

# Sudah ada TUI hop yang jalan? (proses opencode-hop.exe tanpa argumen)
$running = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -eq "opencode-hop.exe" -and $_.CommandLine -and ($_.CommandLine -notmatch "serve|--version|run_headless")
}
if ($running) { exit 0 }

New-Item -ItemType Directory -Force $install | Out-Null
$env:OPENCODE_TJK_POOL = $pool
$env:TJK_FARM_GOAL = "1000000"
$env:OPENCODE_TJK_FARM = "1"
$out = Join-Path $install "farm-tui.log"
Log "menjalankan farm TUI"
$q = [char]34
$cmd = "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command " + $q + "& '$exe' *> '$out'" + $q
$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd }
Log ("farm pid=" + $r.ProcessId + " rc=" + $r.ReturnValue)
exit 0
