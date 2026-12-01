# Test Report — Paduka Rezz TV Remote 6.3.0+14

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
- GitHub Actions is the authority for actual Flutter format/analyze/test and Android release build results.


## V6.3.0 regression coverage added

- `selectPreferredLocalIpv4` prefers a Wi-Fi address in the selected TV's /24 prefix and rejects loopback/link-local candidates.
- VPN status produces an explicit diagnostic warning when the native network status reports `TRANSPORT_VPN`.
- Connection state tests ensure a previous timeout does not override a newer disconnected state.
- Device metadata tests cover malformed/blank/oversized favorites and bounded history display fields.
- Device Center widget tests cover reconnect availability and disabled scan-progress state.

## Validation boundary

This packaging environment does not contain Flutter/Dart or Android SDK. The new source has not been locally formatted, analyzed, run through `flutter test`, compiled with Gradle, installed on a phone, or tested against a physical TV in this turn. The included GitHub Actions workflow is configured to perform formatting, analysis, tests, APK/AAB builds, checksums, and full-source ZIP packaging after the user pushes the archive. No V6.3.0 build success is claimed here.
