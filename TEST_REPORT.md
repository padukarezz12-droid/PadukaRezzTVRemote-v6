# Test Report — Paduka Rezz TV Remote V6

## Pemeriksaan yang dijalankan pada source snapshot di container

| Pemeriksaan | Hasil | Keterangan |
|---|---|---|
| Parse pubspec YAML | PASS | Struktur YAML valid |
| Android manifest/resource XML | PASS* | Dijalankan dengan XML parser; tidak menggantikan AAPT resource linking |
| Launcher resource alias inspection | PASS* | Mipmap alias yang merujuk `@drawable` dihapus; real vector mipmap fallback tersedia |
| Shell syntax bootstrap wrapper | PASS | `bash -n` |
| Relative Dart imports | PASS* | Pemeriksaan referensi path source statis |
| ZIP integrity | PASS | Arsip final diuji CRC setelah dibuat |

## Static checks completed

- YAML parsing untuk `pubspec.yaml` dan workflow: PASS.
- XML parsing untuk Android manifest/resources (11 file): PASS.
- Metadata Quick Settings service, permission, exported flag dan QS_TILE action: PASS.
- Launcher mipmap alias issue statis diperbaiki: alias mipmap yang menunjuk drawable dihapus dan fallback vector mipmap disediakan.
- Seluruh relative Dart imports: PASS.
- Versi pubspec/app_info konsisten: PASS.
- Bash syntax bootstrap script: PASS.

## Unit tests ditambahkan

`test/pairing_code_test.dart` mencakup HEX valid, lowercase, paste dengan pemisah, karakter non-HEX, empty, short dan overlong input.

## Belum dapat dijalankan di lingkungan ini

| Perintah/pengujian | Status |
|---|---|
| `flutter pub get` | NOT RUN — Flutter/Dart tidak tersedia dan git dependency belum diverifikasi dari CI |
| `dart format lib test` | NOT RUN — Dart SDK tidak tersedia |
| `flutter analyze` | NOT RUN — Flutter SDK tidak tersedia |
| `flutter test` | NOT RUN — Flutter SDK tidak tersedia |
| Kotlin compilation | NOT RUN — Android Gradle toolchain tidak tersedia |
| `flutter build apk --release` | NOT RUN |
| `flutter build appbundle --release` | NOT RUN |
| Inspect TileService declaration from built APK | NOT RUN — APK belum dibangun |
| Quick Settings UI test on Android 10–12 | NOT RUN — no physical device/emulator |
| Android 13+ tile add prompt test | NOT RUN — no physical device/emulator |
| Pairing and TV remote integration | NOT RUN — no physical Android TV |

`PASS*` hanya bermakna pemeriksaan statis sederhana berhasil; bukan klaim compile atau runtime.

## Known risks

- Upstream `android_tv_remote` remains on branch `main`; CI dependency resolution can change if upstream changes. Pin a verified commit SHA and commit `pubspec.lock` after a successful dependency resolution.
- TileService source and manifest are statically inspected only; Android platform compilation is still needed to validate API signatures against the exact SDK.
- Quick Settings state is intentionally based on `last_device_id` in Flutter SharedPreferences and is not a live socket-health indicator.
- System may deny add-tile request; manual Edit flow remains the fallback.
- User must test pairing with TV firmware. The project accepts only protocol HEX codes (0-9/A-F), not general alphabetic codes.
