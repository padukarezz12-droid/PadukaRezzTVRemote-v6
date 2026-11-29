# Troubleshooting — v5.0.0

| Symptom | Likely cause | Action |
|---|---|---|
| `version solving failed` | Flutter/Dart is below the minimum in `pubspec.yaml` or a Git dependency changed | Use Flutter 3.50.1 stable or newer compatible release, run `flutter pub get`, inspect the first resolver error. Do not lower SDK constraints to hide it. |
| Git dependency clone fails | Runner has no network/DNS access to GitHub | Retry in a network-enabled environment and inspect `flutter pub get` log. |
| `android/gradlew` missing | ZIP does not include a generated wrapper JAR | Install Gradle CLI 8.11.1 and run `bash tooling/bootstrap_gradle_wrapper.sh`. CI performs this step automatically. |
| Gradle reports unsupported Java | Java version does not match the Android Gradle Plugin requirements | Use JDK 17 for this project, then verify `java -version`. |
| `flutter analyze` or tests fail | Source-level or SDK/API issue | Fix the first relevant error; do not add broad ignores or delete tests. |
| TV not discovered | TV/phone on different LAN, mDNS filtered, guest Wi-Fi/AP isolation, TV service disabled | Put both devices on the same local network, allow local network traffic, ensure Android TV Remote service is enabled, then scan again. |
| TV discovered but pairing fails | TV does not expose Remote v2, code expired, pairing rejected, stale credentials | Start a new pairing flow; remove stale saved pairing and retry. |
| Remote connects but some buttons do nothing | Firmware/device-specific key support | Treat individual key availability as device-dependent. Bluetooth HID is not implemented in this app. |
| Diagnostics says /24 differs | Network uses a different subnet mask/VLAN or VPN interface is selected | Treat the /24 result as a heuristic; verify router and TV network settings. |
| APK installs, but Play rejects AAB | Current release config uses debug signing | Owner must configure a real upload keystore through protected CI secrets and validate Play Console requirements. Never put the key in the source ZIP. |
| No APK/AAB artifact | Build step failed before producing the output | Open Actions logs and read the earliest build error. Artifact upload does not turn a failed build green. |

## Pairing code ditolak

- Android TV Remote v2 HEX pairing menggunakan enam karakter `0–9` dan `A–F`.
- Huruf kecil otomatis diubah menjadi uppercase.
- Pastikan kode masih tampil/berlaku pada TV; mulai ulang pairing dari aplikasi dan TV bila kode berganti.
- Jangan masukkan karakter G–Z karena tidak termasuk alfabet HEX untuk mode pairing ini.
- Pairing dibatalkan jika tombol Batal ditekan; tidak ada kode yang dikirim dalam keadaan kosong.

## Quick Settings Tile tidak muncul

- Pastikan perangkat berjalan minimal Android 7.0 (API 24) untuk TileService.
- Android 10–12: buka notification shade → Edit, kemudian cari Paduka Rezz TV Remote pada daftar tile yang tersedia.
- Android 13+: buka aplikasi → Pengaturan → Quick Settings Tile dan terima permintaan sistem. Android dapat menolak permintaan; jika begitu gunakan Edit Quick Settings.
- Pada Android 6.0/API 23, Quick Settings Tile tidak didukung.
