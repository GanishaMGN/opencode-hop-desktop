# opencode-hop untuk OpenCode Desktop (Windows)

Skrip ini membuat **OpenCode Desktop** memakai **opencode-hop** sebagai backend,
menjalankan farm pool akun gratis, lalu menjaga hop tetap aktif setiap kali
OpenCode Desktop update.

Repo ini **tidak menyimpan binary**. Installer mengunduh opencode-hop resmi
v2.5.1 (264 MB) dari GitHub, memverifikasi SHA256, mem-patch-nya, lalu memasang
ke CLI desktop Anda.

> Proyek hop aslinya: https://github.com/TkgJamuKeliling/opencode-hop
> Skrip di repo ini hanya alat pemasangan/penjaga untuk desktop.

---

## Kebutuhan

- Windows 10/11 (x64).
- **OpenCode Desktop** sudah terpasang.
  Default: `%LOCALAPPDATA%\Programs\@opencode-aidesktop`.
- PowerShell 5.1 (bawaan Windows).
- Koneksi internet saat pemasangan pertama (unduh hop ±264 MB).
- Node.js + Playwright untuk farm pool gratis:
  `npm install playwright` di `%USERPROFILE%\.opencode-registrar`
  (dicari relatif terhadap `run_headless.js`).

---

## Pemasangan (laptop baru)

Buka **PowerShell** (tidak perlu admin), lalu:

```powershell
git clone https://github.com/GanishaMGN/opencode-hop-desktop.git
cd opencode-hop-desktop
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Installer akan:

1. Membaca versi CLI OpenCode Desktop Anda (mis. `2.4.1`).
2. Mengunduh `opencode-hop-windows-x64.exe` v2.5.1 dan mencocokkan SHA256.
3. Mem-patch versi + channel hop agar cocok dengan desktop.
4. Membackup CLI resmi Anda.
5. Mengganti CLI desktop (dan CLI staged) dengan hop.
6. Mematikan update otomatis (default) agar patch tidak tertimpa.
7. Menjalankan desktop dan memverifikasi service.
8. Mendaftarkan penjaga otomatis **OpenCode Hop Watch**.

Saat diminta konfirmasi, jawab `y`. Desktop akan tertutup dan terbuka lagi.

### Opsi installer

```powershell
# tanpa konfirmasi
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes

# biarkan update otomatis tetap aktif (penjaga akan menangani setelah update)
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -KeepAutoUpdate

# ikut mengganti ~/bin/opencode.exe (opsional)
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -UpdateUserBin
```

---

## Verifikasi

```powershell
# status terakhir penjaga
Get-Content "$env:USERPROFILE\.config\opencode\hop-desktop\status.json"

# cek langsung (tidak mengubah apa pun)
powershell -NoProfile -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\watch-hop-desktop.ps1" -CheckOnly
```

Hasil sehat:

```
HEALTHY hop aktif (v2.4.1, channel=dev)
```

Cek manual lain:

```powershell
# service yang dibaca desktop
Get-Content "$env:USERPROFILE\.local\state\opencode\service.json"

# versi CLI yang dipakai
& "$env:LOCALAPPDATA\Programs\@opencode-aidesktop\resources\opencode-cli.exe" --version
```

---

## Penjaga otomatis (setelah update desktop)

Scheduled Task **OpenCode Hop Watch** berjalan:

- saat login, dan
- setiap 10 menit.

Yang dilakukan:

1. Membaca versi desktop (`resources\opencode-cli.version`).
2. Membandingkan hash CLI `resources` + CLI staged dengan binary hop yang dipatch.
3. Kalau berbeda (habis update / CLI diganti): patch ulang hop untuk versi baru,
   pasang, restart desktop, lalu verifikasi.
4. Verifikasi: `service.json`, `/api/info`, dan log server harus `channel=dev`.
5. Kalau gagal: desktop **dikembalikan ke CLI resmi** + notifikasi, supaya tidak
   rusak. Hop perlu build baru untuk versi desktop tersebut.
6. Menjalankan `start-hop-farm.ps1` supaya farm pool akun gratis tetap hidup.

Log: `%USERPROFILE%\.config\opencode\hop-desktop\watch.log`

Hentikan penjaga sementara:

```powershell
# buat file penanda
New-Item -ItemType File -Force "$env:USERPROFILE\.config\opencode\hop-desktop\disabled.flag"
```

Hapus task sepenuhnya:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\register-hop-watch.ps1" -Unregister
```

---

## Kebijakan update desktop

Default installer: **update otomatis dimatikan** supaya hop stabil.

- `resources\app-update.yml` → `app-update.yml.disabled-hop`
- Update yang sudah terunduh dipindah ke `pending.disabled-hop`

Aktifkan lagi kapan saja:

```powershell
powershell -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\enable-updates.ps1"
# lalu tutup & buka desktop
```

Dengan update aktif, penjaga akan mencoba memasang ulang hop setelah update.
Kalau versi desktop baru tidak kompatibel dengan hop 2.5.1, desktop otomatis
kembali ke CLI resmi.

---

## Model gratis & farm pool

Di laptop ini farm hop sudah diaktifkan. Model gratis yang tersedia setelah pool terisi:

- `cloudflare/@cf/qwen/qwen3.8-27b`
- `cloudflare/@cf/google/gemma-4-26b-a4b-it`
- `tokenharbor/*:free` (4 model)
- `spacehost/*` (2 model)
- `bazaarlink/*` (3 model)

Pool akun disimpan di:

```
%USERPROFILE%\.config\opencode\tjk-pool.txt
```

Format:

```
thk thk_live_xxx
cf <accountId> <token>
sh <key>
bl <key>
```

### Cara kerja farm

- `start-hop-farm.ps1` menjalankan proses TUI `~/bin/opencode-hop.exe` secara
  tersembunyi (env: `OPENCODE_TJK_FARM=1`, `OPENCODE_TJK_POOL=...`,
  `TJK_FARM_GOAL=1000000`).
- Farm hanya aktif di mode TUI (bukan `serve --service`), lalu memanggil
  `node run_headless.js --provider <id> --bulk <N> --now` untuk
  tokenharbor / cloudflare / spacehost / bazaarlink.
- Farm dijalankan ulang otomatis oleh penjaga (setiap 10 menit / saat login).
- Playwright wajib ada di `%USERPROFILE%\.opencode-registrar\node_modules\playwright`.

Catatan Windows: hop membaca pool lewat `%HOME%`. Jika `HOME` kosong, path
menjadi `C:\.config\opencode\tjk-pool.txt`. `start-hop-farm.ps1` otomatis:

- membuat junction `C:\.config\opencode` → `%USERPROFILE%\.config\opencode`, dan
- menyetel env user `OPENCODE_TJK_POOL` ke file pool.

Tanpa itu, request `cloudflare/...` gagal dengan `Authentication error`.

---

## Kembali ke OpenCode resmi

```powershell
powershell -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\restore-official-desktop.ps1"
```

Desktop restart memakai CLI resmi, update otomatis diaktifkan lagi, dan penjaga
dimatikan (`disabled.flag`).

Hapus semuanya sekaligus:

```powershell
powershell -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\uninstall.ps1" -RemoveFiles
```

---

## Cara kerja teknis

Desktop mencocokkan versi CLI secara exact dengan
`resources\opencode-cli.version`, dan mencari service di
`%USERPROFILE%\.local\state\opencode\service.json`.

Hop resmi v2.5.1 melaporkan versi `2.5.1` dan memakai `service-hop.json` (channel `hop`).
Patch mengubah dua string di binary (panjang sama):

```
var Ms="2.5.1",UL="hop"   →   var Ms="<VERSI_DESKTOP>",UL="dev"
```

- `Ms` = versi yang dilaporkan (harus sama dengan versi CLI desktop).
- `UL="dev"` = memakai `service.json` yang dibaca desktop.
- Channel `dev` juga membuat hop memakai database standar
  `%USERPROFILE%\.local\share\opencode\opencode.db`, sehingga **riwayat lama tetap ada**.
- SHA256 binary resmi v2.5.1:
  `C22AA2C73D68B2E2E47C5A4F692DA61CF58CCD7013C055383A6B920A3F225E07`

Karena patch butuh panjang string yang sama, versi desktop harus format `x.y.z`
(5 karakter, mis. `2.4.1`). Versi seperti `2.10.0` (6 karakter) belum didukung.

---

## Troubleshooting

**Desktop tidak mau terbuka / backend error**
```powershell
powershell -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\restore-official-desktop.ps1"
```

**Penjaga bilang UNHEALTHY**
Lihat `watch.log`. Kalau hop tidak kompatibel dengan versi desktop, biarkan
desktop memakai CLI resmi sampai ada build hop yang cocok.

**Model cloudflare gagal: Authentication error**
Pastikan pool ada di `%USERPROFILE%\.config\opencode\tjk-pool.txt`, lalu jalankan
`start-hop-farm.ps1` (membuat junction + env `OPENCODE_TJK_POOL`), dan restart desktop
sekali supaya service mewarisi env baru. Cek cepat:

```powershell
$env:OPENCODE_DISABLE_AUTOUPDATE="1"
& "$env:USERPROFILE\bin\opencode.exe" run --standalone --model "cloudflare/@cf/qwen/qwen3.8-27b" "Reply exactly: OK"
```

**Farm tidak menambah akun**
Lihat `%USERPROFILE%\.config\opencode\harvest\runs\*.log`. tokenharbor sering
HTTP 429 `free_tier_limit_reached` (kuota gratis upstream habis sementara),
spacehost menolak email disposable, bazaarlink kadang rate-limited — farm akan
mencoba lagi.

**Mau pasang ulang setelah update manual**
```powershell
powershell -ExecutionPolicy Bypass -File `
  "$env:USERPROFILE\.config\opencode\hop-desktop\reapply-after-update.ps1"
```

**Antivirus/Defender menandai binary**
Hop adalah binary pihak ketiga yang dipatch. Tambahkan pengecualian hanya kalau
Anda memang mempercayai sumbernya.

---

## Keamanan

- Jangan pernah commit token, password, atau API key ke repo.
- Token GitHub yang pernah dibagikan di chat sebaiknya segera di-revoke:
  https://github.com/settings/tokens
- Gunakan token dengan scope minimal dan hapus setelah selesai.

## Lisensi

MIT untuk skrip di repo ini. opencode-hop mengikuti lisensi proyek aslinya.


---

## OpenCode Unlimited (opencode-unlimited-proxy)

Untuk memakai model gratis OpenCode (`opencode/*-free`) tanpa kena limit per-IP,
dipakai gateway lokal [opencode-unlimited-proxy](https://github.com/ebouther/opencode-unlimited-proxy)
(engine `opencode2api` v1.5.2, binary Windows native — tanpa Docker/WSL).

- Lokasi: `%USERPROFILE%\.config\opencode\opencode2api\`
  - `opencode2api_v1.5.2_windows_amd64\opencode2api.exe`
  - `config.json`: `anonymous: true`, `models.free_only: true`,
    `warp: { enabled: true, stack: ipv4, pool_size: 4 }`, `server_keys: ["local-test-key"]`
- API: `http://127.0.0.1:8080/v1` (key `local-test-key`), WebUI: `http://127.0.0.1:8081`
- Di-start otomatis oleh penjaga lewat `start-o2a.ps1` (idempotent, cek `/healthz`).
- Di `opencode.json` ditambahkan provider `unlimited` (OpenCode Unlimited) berisi 10 model gratis;
  default model: `unlimited/deepseek-v4.1-flash-free`.

Catatan:
- WARP IPv4 adalah NAT bersama Cloudflare; kalau exit sedang penuh, engine rotasi exit
  (429) sampai ada yang punya kuota. Untuk hasil terbaik di Linux dengan IPv6 /64,
  set `warp.stack: "ipv6"` dan `source_ipv6`.
- Kuota gratis OpenCode dihitung per blok egress (/64 IPv6 atau /32 IPv4), reset harian 00:00 UTC.
- Model hop pool (`combo/HOP-deepseek-v4.1-flash`, `tokenharbor/*`, `cloudflare/*`)
  tetap tersedia dan tidak bergantung pada gateway ini.
