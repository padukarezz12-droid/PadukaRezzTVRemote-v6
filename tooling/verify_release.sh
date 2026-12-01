#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

EXPECTED_VERSION='6.3.0+14'
grep -qx "version: ${EXPECTED_VERSION}" pubspec.yaml
grep -qx "const String appVersion = '6.3.0';" lib/src/app_info.dart
grep -qx "const int appBuildNumber = 14;" lib/src/app_info.dart

flutter --version
java -version
flutter pub get --enforce-lockfile
dart format lib test
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test --reporter expanded
flutter build apk --release
flutter build appbundle --release

APK='build/app/outputs/flutter-apk/app-release.apk'
AAB='build/app/outputs/bundle/release/app-release.aab'
test -s "$APK"
test -s "$AAB"
mkdir -p build/release-checksums
sha256sum "$APK" "$AAB" | tee build/release-checksums/SHA256SUMS.txt
printf '\nRelease validation completed. APK/AAB are debug-signed for personal testing.\n'
