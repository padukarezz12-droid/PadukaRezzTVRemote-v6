# Audit Report — Paduka Rezz TV Remote 6.1.0+12

## Source reviewed

The reviewed basis is the user-provided `PadukaRezzTVRemote-v6-main.zip`, a Flutter source snapshot at version `6.0.0+11`. This was a source archive, not a verified working tree checkout; its original Git history and current remote branch state were not available inside the archive.

## Baseline architecture

- Android TV Remote Protocol v2 through `android_tv_remote`, including discovery and TLS pairing.
- `lib/src/core/` contains connection state, error classification, device persistence, and HEX pairing validation.
- `lib/src/diagnostics/` contains diagnostics model/service/UI.
- `lib/src/remote_home.dart` originally contained dashboard, remote, keyboard, apps, settings, saved-device screens and reusable control widgets in one large source file.
- Native Android includes a Quick Settings Tile service and discovery MethodChannel support.
- Original project version: `6.0.0+11`; application ID: `com.padukarezz.tvremote`.

## V6.1 changes applied

1. Added persistent theme mode selection: System, Light, and Dark. The default remains Dark to preserve the existing appearance on first launch.
2. Added five persisted accent presets: Teal, Blue, Violet, Amber, and Rose.
3. Added centralized semantic palette tokens in `lib/src/design/app_palette.dart`, consumed by the app shell, remote UI, and diagnostics.
4. Added a persistent optional system click sound preference. Existing haptic preference and its key are retained.
5. Added a configurable 5–60 second timeout around new and saved device connection attempts. On timeout, the remote is explicitly disconnected because a Dart `Future.timeout` does not cancel the underlying operation.
6. Split reusable remote UI component classes into `lib/src/remote_home_components.dart` using a Dart `part` to preserve access to existing private state and avoid a risky protocol rewrite.
7. Added unit tests for settings defaults, persistence, clamping, and invalid stored values.
8. Tightened the GitHub Actions pipeline: formatting is normalized and verified, analyzer and tests run, APK/AAB outputs must exist and be non-empty, SHA-256 checksums are generated, and the artifact is versioned 6.1.0.
9. Updated release notes and VPS push guide.

## Compatibility preserved

- Application ID `com.padukarezz.tvremote` is unchanged.
- Existing `auto_reconnect`, `haptics_enabled`, and `live_keyboard` preference keys are unchanged.
- Android TV Remote Protocol v2 discovery, TLS pairing flow, remote command mappings, saved devices, favorites/history, diagnostics, and Quick Settings Tile implementation were not replaced.
- Single active TV session remains an upstream library limitation.

## Dependency reproducibility

The source archive includes `pubspec.lock`; its `android_tv_remote` entry records resolved commit `ab353a8087d0864f4b7155c74661c12991300d26` while the pubspec declares branch `main`. CI now runs `flutter pub get --enforce-lockfile` to guard the committed resolution.

## Validation limits

Flutter and Dart SDKs were not installed in the editing environment. Therefore `dart format`, `flutter analyze`, `flutter test`, Android Gradle compilation, APK/AAB packaging, and real TV integration tests were not executed here. No successful build is claimed. GitHub Actions is the required compile/test verification after pushing.

## Owner-side device verification

After CI succeeds, install the APK and test: real TV discovery, six-character HEX pairing, saved-device reconnect, D-pad, volume/media commands, keyboard, touchpad, app shortcuts, Quick Settings Tile, System/Light/Dark appearance, all accent presets, sound/haptics, timeout recovery, and app background/foreground lifecycle.
