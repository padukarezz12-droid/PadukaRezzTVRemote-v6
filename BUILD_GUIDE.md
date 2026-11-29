# Build Guide — Paduka Rezz TV Remote V6

## Prasyarat

- Flutter stable sesuai constraint dalam `pubspec.yaml` (CI menggunakan Flutter 3.50.1).
- JDK 17 dan Android SDK platform/build-tools yang dibutuhkan `compileSdk 36`.
- Gradle CLI 8.11.1 untuk membuat wrapper bila wrapper tidak disertakan.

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
