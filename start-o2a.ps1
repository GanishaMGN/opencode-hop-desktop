# start-o2a.ps1 - pastikan gateway opencode2api (opencode-unlimited-proxy) berjalan.
# Idempotent: kalau /healthz sudah ok, tidak melakukan apa pun.
$ErrorActionPreference = "Continue"
$dir = Join-Path $env:USERPROFILE ".config\opencode\opencode2api"
$log = Join-Path $dir "o2a-watch.log"
$exe = Get-ChildItem $dir -Recurse -Filter "opencode2api*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $exe) { Add-Content $log ("$(Get-Date -Format o) exe tidak ditemukan"); exit 0 }
function Log([string]$m) { "$(Get-Date -Format o) $m" | Out-File -FilePath $log -Append -Encoding utf8 }

try {
    $h = Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:8080/healthz" -TimeoutSec 5
    if ($h.StatusCode -eq 200) { exit 0 }
} catch {}

$out = Join-Path $dir "engine.log"
Log "menjalankan opencode2api"
Start-Process -FilePath $exe.FullName -ArgumentList @("-config", (Join-Path $dir "config.json")) -WorkingDirectory $dir -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError ($out + ".err") | Out-Null
Start-Sleep -Seconds 12
try {
    $h = Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:8080/healthz" -TimeoutSec 8
    Log ("healthz ok: " + $h.Content.Substring(0, [Math]::Min(200, $h.Content.Length)))
} catch { Log ("healthz gagal: " + $_.Exception.Message) }
exit 0
