# eeelmao SaveInstance

Versi saveinstance milik **eeelmao0o** untuk mem-backup place Roblox milik sendiri, lengkap dengan menu UI dan **Laporan Asset** untuk mengecek izin asset.

> Berbasis **UniversalSynSaveInstance https://discord.gg/wx4ThpAsmw** karya phoriah, dilisensikan di bawah [AGPL-3.0](LICENSE). Kode asli bukan buatan eeelmao0o; perubahan di versi ini dicatat di [PATCHES.md](PATCHES.md).

## Cara pakai

Jalankan di executor:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/eeelmao0o/UniversalSynSaveInstance/refs/heads/fix/union-geometry/menu.luau"))()
```

Menu punya dua tab:

| Tab | Isi |
|---|---|
| **Save Place** | Tombol save dengan pilihan opsi: Safe Mode, Decompile, Nil instances, Archivable, karakter pemain, Union jadi Part, README, format binary/XML, mode Optimized/Full, nama file. |
| **Laporan Asset** | Daftar semua asset yang dipakai map (mesh, union, tekstur, suara, animasi, UI, langit) beserta pemiliknya. Asset yang bukan milik pemilik game ditandai merah: itulah yang memunculkan *"User is not authorized to access Asset"* di Studio. Bisa difilter, dicari, disorot di map, dan di-export ke CSV. |

Laporan Asset juga bisa dijalankan sendiri:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/eeelmao0o/UniversalSynSaveInstance/refs/heads/fix/union-geometry/dev/asset_report.luau"))()
```

Kalau GitHub tidak bisa diakses, menu memakai salinan lokal di folder `ussi_dev/` pada workspace executor.

## Perbedaan dengan versi asli

- **Union tidak lagi hilang.** Geometri union (`AssetId`) dibaca lewat `gethiddenproperty` dulu, lalu jalur UGC. Satu union yang gagal tidak lagi membuat semua union berikutnya kosong.
- **Menu UI** dengan tab Save Place dan Laporan Asset, tema gelap dengan aksen merah.
- **Laporan Asset** untuk mencari asset yang perlu izin grup/akun.

Detail teknis: [PATCHES.md](PATCHES.md).

## Catatan

- Saveinstance hanya bisa menyimpan apa yang ada di client. `ServerScriptService`, `ServerStorage`, dan script server tidak pernah ikut. Untuk game milik sendiri, membuka place langsung dari Roblox Studio tetap cara paling lengkap.
- Asset private hanya bisa dimuat di Studio oleh pemiliknya atau experience yang diberi izin. Pakai Laporan Asset untuk melihat asset mana yang perlu dipindah ke grup atau diberi izin.
- Gunakan untuk place milikmu sendiri dan sesuai Terms of Use Roblox.

## Pengembangan

```powershell
# salin hasil edit ke workspace executor (dan hapus cache lama)
.\dev\sync.ps1 -Workspace "C:\path\ke\executor\workspace" -ClearCache
```

Lalu di executor jalankan `getgenv().ESI_PREFER_LOCAL = true` sebelum loadstring menu supaya memakai salinan lokal.

## Lisensi

[AGPL-3.0](LICENSE), termasuk syarat tambahan Section 7(b): kredit `UniversalSynSaveInstance https://discord.gg/wx4ThpAsmw` wajib dicantumkan, kepemilikan kode asli tidak boleh diklaim, dan LICENSE wajib disertakan.
