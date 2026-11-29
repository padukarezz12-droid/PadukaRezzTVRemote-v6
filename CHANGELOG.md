# Changelog

## 6.0.0+11 — V6 Full Upgrade

- Memperbaiki pairing input yang sebelumnya membatasi entry ke angka saja.
- Menambahkan model validasi enam karakter hexadecimal 0–9/A–F; lowercase dinormalisasi uppercase.
- Menerima paste kode dengan pemisah visual whitespace/hyphen/colon.
- Tombol Pairkan hanya aktif jika kode valid; menambahkan penghitung karakter dan clear input.
- Menambahkan native Android Quick Settings `TileService`, icon, manifest registration, dan click-to-launch.
- Menambahkan API Android 13+ untuk meminta pengguna menambahkan tile; Android 10–12 menggunakan instruksi manual.
- Tile menunjukkan status perangkat terakhir dipilih/tersimpan tanpa mengklaim socket sedang aktif.
- Memperbarui versionName/versionCode dan artifact naming ke 6.0.0+11.
- Menambahkan unit tests untuk validasi pairing HEX.
- Menambahkan checksum release artifacts pada workflow.

## 5.0.0+10 — Base snapshot

- Device favorites/history store, diagnostics, error handling, adaptive icon dan CI workflow dari source basis yang tersedia.
