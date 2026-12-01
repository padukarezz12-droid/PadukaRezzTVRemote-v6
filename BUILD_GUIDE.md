# Build Guide — Paduka Rezz TV Remote V6

## Prasyarat

- Flutter stable sesuai constraint dalam `pubspec.yaml` (CI menggunakan Flutter 3.50.1).
- JDK 17 dan Android SDK platform/build-tools yang dibutuhkan `compileSdk 36`.
- Gradle 9.3.1 untuk membuat wrapper bila wrapper tidak disertakan (sesuai versi wrapper yang dikomit).

## Perintah

```bash
flutter --version
java -version
flutter pub get
if [ ! -f android/gradlew ]; then bash tooling/bootstrap_gradle_wrapper.sh; fi
dart format lib test
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

## Quick Settings

- Build/install APK pada Android 10+ untuk menguji TileService.
- Android 10–12: buka panel Quick Settings, pilih Edit, lalu tarik tile Paduka Rezz TV Remote ke area aktif.
- Android 13+: buka aplikasi → Pengaturan → Quick Settings Tile → setujui prompt sistem.
- Jika prompt ditolak, pengguna tetap dapat menambah tile secara manual melalui Edit.
- Setelah tile ditekan, aplikasi dibuka. Tile state ACTIVE berarti perangkat terakhir tersimpan, bukan koneksi aktif.

## Signing

`release` masih memakai debug signing dari snapshot dasar. Siapkan upload keystore sendiri dan configure Gradle signing via secrets CI sebelum distribusi publik. Jangan commit keystore atau password.

## GitHub Actions

Push ke `main`/`master`, buat pull request, atau jalankan workflow manual dari tab Actions. Periksa status semua step; artifact hanya dianggap valid bila build job sukses.


## V6.3.0+14 release checks

Before pushing the upgrade branch, run `dart format lib test`, `flutter analyze`, and `flutter test --reporter expanded`. GitHub Actions repeats the checks and builds both release APK and AAB artifacts. Download `paduka-rezz-tv-remote-v6.3.0-android` from the successful workflow run.

The release build is debug-signed for personal device testing. Configure private release signing through GitHub Actions secrets before publishing to an app store.


## Complete source ZIP

The GitHub Actions workflow also publishes `paduka-rezz-tv-remote-v6.3.0-full-project` after packaging the tracked project source. It contains `.github`, Android runner/Gradle wrapper, Dart source, tests, lockfile, tooling, and documentation. It excludes `.git`, build outputs, `.dart_tool`, caches, local signing keys, and local.properties.

To overlay the archive onto an existing checked-out repository, extract it at the project root, then run `git add -A`, `git commit`, and `git push`. The workflow is configured to trigger from the existing V6.2 upgrade branch as well as main/master and the V6.3 branch. `git push` uses the branch's existing upstream tracking; do not force-push.
