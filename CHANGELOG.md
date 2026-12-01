# Changelog

## 6.3.0+14 — Full-system reliability update

- Improved local network diagnostics to prefer the TV-matching Wi-Fi/Ethernet IPv4 interface over VPN/tunnel candidates.
- Added VPN/tunnel status to native network diagnostics and actionable no-TV-found guidance without suppressing discovery.
- Added Device Center reconnect and scan-progress states, plus saved-device name/IP search and favorites filter.
- Hardened preferences and device metadata against unavailable storage, malformed saved values, and oversized display fields.
- Prevented stale connection errors from overriding a newer disconnected state.
- Added regression coverage and CI packaging for a complete Flutter source ZIP alongside APK/AAB/checksum artifacts.
- Preserved app ID, TLS pairing flow, existing remote controls, dependency lockfile, Android permissions, and Gradle/Kotlin toolchain.


## 6.2.0+13 — Device Center & Material 3 rebuild

- Added a fifth Device Center destination with a live connection panel and device statistics.
- Added quick Home, Back, Play/Pause, Mute, and volume controls, guarded by connection state.
- Added direct access to saved devices, keyboard, diagnostics, and settings.
- Consolidated app-wide Material 3 styling into `AppTheme` and updated semantic palette values.
- Added Device Center widget tests and an explicit V6.2.0 version metadata test.
- Updated CI push targeting and Android artifact naming for the V6.2.0 upgrade branch.
- Preserved the existing Android TV Remote v2 transport, pairing storage, native Quick Settings Tile, Gradle/AGP/Kotlin toolchain, and locked dependencies.


## 6.1.0+12 — Ultimate polish

- Added persistent Dark, Light, and System appearance modes.
- Added five selectable accent color presets with app-wide palette tokens.
- Added optional system click feedback while preserving the existing haptic preference.
- Added a configurable 5–60 second connection timeout; timed-out attempts explicitly disconnect the remote session.
- Split reusable remote-control UI components into a dedicated Dart part file.
- Updated diagnostics and remote surfaces to use semantic theme colors.
- Tightened GitHub Actions formatting validation and required APK/AAB output verification.
- Added unit tests for settings defaults, persistence, and input clamping.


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
