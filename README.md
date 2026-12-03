# opencode-hop untuk OpenCode Desktop (Windows)

Skrip ini membuat **OpenCode Desktop** memakai **opencode-hop** sebagai backend,
lalu menjaga hop tetap aktif setiap kali OpenCode Desktop update.

Repo ini **tidak menyimpan binary**. Installer mengunduh opencode-hop resmi
v2.3.5 (233 MB) dari GitHub, memverifikasi SHA256, mem-patch-nya, lalu memasang
ke CLI desktop Anda.

> Proyek hop aslinya: https://github.com/TkgJamuKeliling/opencode-hop
> Skrip di repo ini hanya alat pemasangan/penjaga untuk desktop.

---

## Kebutuhan

- Windows 10/11 (x64).
- **OpenCode Desktop** sudah terpasang.
  Default: `%LOCALAPPDATA%\Programs\@opencode-aidesktop`.
- PowerShell 5.1 (bawaan Windows).
- Koneksi internet saat pemasangan pertama (unduh hop ±233 MB).
- Tidak perlu Node.js untuk pemasangan (patching dilakukan oleh PowerShell).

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
2. Mengunduh `opencode-hop-windows-x64.exe` v2.3.5 dan mencocokkan SHA256.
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
Kalau versi desktop baru tidak kompatibel dengan hop 2.3.5, desktop otomatis
kembali ke CLI resmi.

---

## Model gratis

- Model `opencode/...-free` jalan tanpa kunci.
- Model `tokenharbor/...:free` butuh kunci Token Harbor (`thk_live_...`).
  Tanpa kunci muncul: `No valid API key found`.

Isi kunci milik Anda sendiri (kalau ada) di:

```
%USERPROFILE%\.config\opencode\tjk-hop-pool.txt
```

Format:

```
thk thk_live_xxxxxxxxxxxxxxxx
```

Lalu restart desktop.

Fitur "farm" hop (pendaftaran akun otomatis massal) **tidak** dijalankan oleh
skrip ini dan tidak disarankan.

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

Hop resmi melaporkan versi `2.3.5` dan memakai `service-hop.json` (channel `hop`).
Patch mengubah dua string di binary:

```
var jH="2.3.5",Zc="hop"   →   var jH="<VERSI_DESKTOP>",Zc="dev"
```

- `jH` = versi yang dilaporkan (harus sama dengan versi CLI desktop).
- `Zc="dev"` = memakai `service.json` yang dibaca desktop.
- Channel `dev` juga membuat hop memakai database standar
  `%USERPROFILE%\.local\share\opencode\opencode.db`, sehingga **riwayat lama tetap ada**.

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
