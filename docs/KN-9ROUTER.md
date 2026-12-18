# KN 9router + opencode2api (OpenCode Unlimited)

Dokumentasi setup server KN untuk model gratis OpenCode tanpa limit per-IP.
**Jangan menaruh API key / password di file ini.**

## Server

- SSH: `ketapang@116.0.2.238` port `1507`, key `~/.ssh/kn_bts_ed25519` (sudo NOPASSWD).
- 9router v0.6.1 berjalan via PM2 (`pm2 restart 9router`), listen `0.0.0.0:20128`.
- DB 9router: `/home/ketapang/.9router/db/data.sqlite`.
- Public API: `https://ai.knservice.my.id/v1` (lewat Cloudflare tunnel `cloudflared-kn`).

## Gateway opencode2api

- Lokasi: `/home/ketapang/opencode2api/`
- Binary: `/home/ketapang/opencode2api/opencode2api_v1.5.2_linux_amd64/opencode2api`
- Config: `/home/ketapang/opencode2api/config.json` (chmod 600)
- Unit systemd: `opencode2api.service` (enabled, `Restart=always`), log append ke
  `/home/ketapang/opencode2api/engine.log`
- Listen: API `127.0.0.1:18080`, WebUI `127.0.0.1:18081` (port 8080 dipakai bts-server)
- `anonymous: true`, `models.free_only: true`, `server_keys: ["local-test-key"]`
- `warp: { "enabled": true, "stack": "ipv6", "pool_size": 4 }`

Kenapa `stack: "ipv6"`: WARP IPv4 memakai NAT bersama Cloudflare sehingga cepat
kena 429. Dengan stack ipv6, tiap exit WARP mendapat blok IPv6 /64 sendiri sehingga
kuota fresh; KN tidak punya IPv6 publik keluar, tapi handshake WARP otomatis
fallback ke endpoint IPv4 dan egress tetap IPv6.

Cek kesehatan:

```bash
systemctl status opencode2api --no-pager
curl -s http://127.0.0.1:18080/healthz
curl -s -H "Authorization: Bearer local-test-key" http://127.0.0.1:18080/v1/models
```

## Integrasi ke 9router

Data di tabel SQLite:
- `providerNodes`: id `openai-compatible-chat-opencode2api`, type `openai-compatible`,
  name `OpenCode Unlimited`, data `{"prefix":"unlimited","apiType":"chat","baseUrl":"http://127.0.0.1:18080/v1"}`
- `providerConnections`: provider `openai-compatible-chat-opencode2api`, authType `apikey`,
  name `OpenCode Unlimited`, apiKey `local-test-key`, active.

Model yang muncul di 9router (auto-discovery dari `/v1/models` gateway):
`unlimited/big-pickle`, `unlimited/deepseek-v4.1-flash-free`,
`unlimited/flint-v1.1-free`, `unlimited/hy4-flash-free`, `unlimited/iceman-free`,
`unlimited/mimo-v2.6-flash-free`, `unlimited/muse-ember-1.1-free`,
`unlimited/nemotron-3.5-lightning-free`, `unlimited/nemotron-3.5-super-vl-free`,
`unlimited/subq-savant-1.4-free`.

Combo:
- `free-auto` -> `["unlimited/deepseek-v4.1-flash-free", "unlimited/muse-ember-1.1-free"]`
- Alias bare model: combo dengan nama = ID model, mis. `deepseek-v4.1-flash-free` ->
  `["unlimited/deepseek-v4.1-flash-free"]` (untuk semua 10 model). Ini membuat klien
  yang mengirim `model: "deepseek-v4.1-flash-free"` (tanpa prefix `unlimited/`) tetap jalan.

Kalau mengedit SQLite langsung:
```bash
pm2 stop 9router
# edit /home/ketapang/.9router/db/data.sqlite (backup dulu via sqlite backup)
pm2 start 9router && pm2 save
```

Backup DB yang dibuat saat setup:
`~/.9router/db/data.sqlite.bak-opencode2api-*` dan `data.sqlite.bak-alias-*`.

## Sisi klien (Windows / laptop baru)

Di `~/.config/opencode/opencode.json` tambahkan provider:

```json
"unlimited": {
  "name": "OpenCode Unlimited (KN 9router)",
  "npm": "@ai-sdk/openai-compatible",
  "options": {
    "baseURL": "https://ai.knservice.my.id/v1",
    "apiKey": "<9router-api-key>",
    "timeout": 600000,
    "chunkTimeout": 300000
  },
  "models": { "deepseek-v4.1-flash-free": { "name": "DeepSeek V4.1 Flash 1214 Free (Unlimited)" } }
}
```

Default model: `unlimited/deepseek-v4.1-flash-free`. API key 9router ada di
`~/.local/share/opencode/auth.json` entry `knrouter`.

Provider `knunlimited` (opsional) juga bisa dipakai dengan model key
`unlimited/<id>` (mis. `knunlimited/unlimited/deepseek-v4.1-flash-free`) dan
`free-auto`.

## Catatan operasional

- Jangan jalankan lebih dari satu instance opencode2api di Windows (bentrok port
  8080/8081 dan memicu rate-limit registrasi Cloudflare).
- Gateway lokal Windows (`start-o2a.ps1`) hanya cadangan; exit WARP Windows
  (IPv4 maupun IPv6) sering 429.
- Kalau 9router restart, cek `pm2 logs 9router --lines 50`.
- Gunakan `opencode.exe reload` setelah mengubah `opencode.json`.
