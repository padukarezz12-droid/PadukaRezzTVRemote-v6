# Test Report — Paduka Rezz TV Remote 6.2.0+13

## Changes covered

- Added `AppSettingsStore` tests for safe defaults, persistence, invalid stored values, accent range normalization, and connection-timeout clamping.
- Existing tests for pairing-code validation, connection state, diagnostics, device metadata/history, keyboard text patches, app metadata, and startup error rendering are retained.
- GitHub Actions runs `dart format lib test` in the temporary runner workspace, then verifies the formatted result is stable with `--output=none --set-exit-if-changed`; it then runs `flutter analyze` and the test suite, verifies non-empty APK/AAB outputs, and uploads a combined SHA-256 checksum file. The formatter step does not create a commit back to this repository.

## Validation performed in this workspace

- Source and project configuration were inspected and edited.
- GitHub Actions YAML and Android XML are checked separately by the packaging process.
- Flutter/Dart SDK is not installed in this workspace, so `dart format`, `flutter analyze`, `flutter test`, APK build, and AAB build were NOT run here.
- No physical Android TV is connected; discovery, TLS pairing, Quick Settings Tile behavior, and real remote commands remain device-side checks.

## Required verification after pushing

Run the repository GitHub Actions workflow and confirm all quality checks and both release builds pass. Then install the APK on Android and verify discovery, hexadecimal pairing, saved-device reconnect, D-pad, volume/media, keyboard, touchpad, Quick Settings Tile, all three theme modes, accent presets, sound/haptic settings, and timeout recovery.

Do not treat this report as a successful build certificate until GitHub Actions completes successfully.


## V6.2.0 validation additions

- Added widget coverage for Device Center summaries, quick key dispatch, and disconnected-state gating.
- Run `bash /path/to/paduka-v620-full-upgrade/verify_build.sh` to format, resolve locked dependencies, analyze, test, build APK/AAB, and generate checksums. No build result is assumed until this script completes successfully.
