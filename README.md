# PADUKA REZZ TV REMOTE — V6.2.0+13

Project Flutter untuk mengontrol Android TV / Google TV melalui jaringan lokal menggunakan **Android TV Remote Protocol v2** (TLS pairing dan control channel). V6.1 dikembangkan dari source snapshot V6.0.0 dan mempertahankan identitas serta protokol aplikasi. Identitas paket tetap `com.padukarezz.tvremote`.

## Fitur yang dipertahankan dari V5

- Discovery Android TV melalui dependency `android_tv_remote`.
- Pairing TLS dan penyimpanan credential oleh library remote.
- Remote D-pad, OK, Back, Home, Menu, volume, mute, media, Power, channel, touchpad, numpad dan shortcut aplikasi.
- Input keyboard, live text injection, manual send, dan Backspace.
- Device manager: saved devices, rename, favorite, riwayat koneksi, remove, reconnect.
- Diagnostics, centralized error classification, sanitasi informasi sensitif, dan pengaturan auto reconnect.
- Material 3 adaptive interface, navigasi lima tab, dan semantic palette.


## V6.1 Ultimate improvements

- Persistent Dark, Light, and System themes.
- Five accent presets: Teal, Blue, Violet, Amber, and Rose.
- Optional system click feedback, alongside the existing haptic preference.
- Configurable connection timeout from 5 to 60 seconds. A timed-out connection attempt explicitly disconnects the remote session.
- Shared semantic palette tokens for the app shell, remote screens, and diagnostics.
- Reusable remote UI components are separated into `remote_home_components.dart`.
- GitHub Actions formats Dart sources in the temporary CI workspace, verifies formatter stability, runs analysis/tests, confirms APK/AAB files, and uploads SHA-256 checksums.

The existing `auto_reconnect`, `haptics_enabled`, and `live_keyboard` preference keys are retained. Existing Android TV Remote Protocol v2 discovery, TLS pairing, and remote-command integration remain in place.

## Fitur V6 baru

### Pairing code

Pairing dialog menggunakan keyboard teks dan menerima kode hexadecimal 6 karakter (`0–9`, `A–F`) sesuai encoding HEX Android TV Remote v2. Huruf kecil dinormalisasi menjadi uppercase. Paste dengan pemisah spasi/tanda hubung didukung. Huruf selain A–F tidak dianggap valid. Ini bukan kode alfanumerik A–Z umum.

### Android Quick Settings Tile

Native `PadukaRemoteTileService` terdaftar pada Android manifest dengan `BIND_QUICK_SETTINGS_TILE`. Tile memakai vector icon dan membuka aplikasi. Pada Android 13/API 33 ke atas menu Settings menyediakan permintaan resmi `StatusBarManager.requestAddTileService`; pengguna tetap harus menyetujui dialog sistem. Pada Android 10–12, pengguna menambahkan tile secara manual lewat Notification shade → Edit tiles. Tile state `ACTIVE` berarti ada TV terakhir yang dipilih/tersimpan, bukan bukti socket remote sedang terhubung.

TileService disediakan pada Android API 24+. Pada API 23 tile tidak tersedia; fitur inti remote tetap dapat digunakan. Launcher resource mempunyai fallback mipmap vector untuk API lama dan adaptive icon untuk Android 8+.

## Protokol dan batasan

- Aplikasi ini mengontrol perangkat yang menyediakan Android TV Remote Protocol v2 di jaringan lokal. Ini bukan ADB, screen mirroring, atau Bluetooth HID.
- Pairing protocol HEX menerima enam karakter hexadecimal; kode format alfanumerik umum tidak boleh dipaksa ke handshake ini.
- Hanya satu TV aktif pada satu waktu sesuai batas library remote. Beberapa TV dapat disimpan.
- Power, media, input text, channel, dan app launch bergantung firmware dan kondisi TV.
- Perangkat dan HP harus berada di jaringan lokal yang dapat saling berkomunikasi. Guest network/client isolation dapat menghalangi discovery.

## Toolchain dan build

Toolchain pada snapshot ini: Flutter 3.50.1 stable di CI, Java 17, Android Gradle Plugin 9.1.1, Gradle Wrapper 9.3.1, Kotlin Gradle Plugin 2.2.10, compile/target SDK 36, dan min SDK mengikuti konfigurasi Flutter (periksa hasil konfigurasi Android saat build). `android_tv_remote` dideklarasikan dari Git branch `main`; `pubspec.lock` menyimpan resolved commit `ab353a8087d0864f4b7155c74661c12991300d26`. Workflow menggunakan `flutter pub get --enforce-lockfile` agar resolusi dependency tidak berubah diam-diam. Build tetap harus diverifikasi melalui GitHub Actions.

```bash
flutter --version
java -version
flutter pub get
bash tooling/bootstrap_gradle_wrapper.sh  # bila wrapper belum tersedia
dart format lib test
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

Output:

- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

Rilis saat ini masih menggunakan debug signing untuk build pengujian, bukan Google Play upload. Pemilik harus membuat upload keystore privat dan mengatur signing melalui secrets/environment di CI. Jangan memasukkan keystore ke repository atau ZIP.

## GitHub Actions

Workflow `.github/workflows/flutter-ci.yml` melakukan setup Java/Flutter/Gradle, `flutter pub get --enforce-lockfile`, format, analyze, tests, APK dan AAB release serta checksum SHA-256. Trigger: push `main`/`master`, pull request, dan manual `workflow_dispatch`. Workflow hanya membuktikan build bila run GitHub Actions benar-benar selesai dengan status sukses.

## Status validasi lingkungan ini

Lingkungan audit tidak mempunyai Flutter/Dart SDK, Android SDK, Gradle CLI, atau akses build Android. Karena itu, source sudah diperiksa statis dan konfigurasi XML/YAML diuji secara lokal, tetapi Flutter analyze/test, Kotlin/Gradle compile, APK/AAB build, APK manifest inspection dan pengujian fisik tile/pairing belum dijalankan. Lihat `TEST_REPORT.md` dan `AUDIT_REPORT.md`.

## Privasi

Discovery hanya berjalan setelah tindakan pengguna. Tile tidak membutuhkan permission runtime tambahan. Manifest menggunakan permission jaringan yang sudah dipakai V5. Riwayat dan favorit lokal menyimpan metadata; credential pairing dikelola dependency remote. Jangan bagikan alamat IP/nama TV dari diagnostic report tanpa meninjaunya.

## V6.2.0+13 — Device Center & Material 3 redesign

- Dedicated Device Center tab with connection state, device address, saved-device/favorite/history totals, and direct management actions.
- Quick controls for Home, Back, Play/Pause, Mute, and volume, using the existing authenticated remote session; controls remain disabled while disconnected.
- Centralized Material 3 theme tokens for dark/light modes, typography, cards, navigation, inputs, dialogs, buttons, chips, and sliders.
- No dependency additions or protocol changes. Existing TLS pairing, saved-device persistence, auto-reconnect, remote D-pad, keyboard, touchpad, apps, diagnostics, and Android Quick Settings Tile stay in place.
