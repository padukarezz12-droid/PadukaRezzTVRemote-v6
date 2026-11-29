# Audit Report — Paduka Rezz TV Remote V6.0.0

## Basis and source-access limitation

The GitHub connector request for `padukarezz12-droid/PadukaRezzTVRemote-v5` returned HTTP 404 and connected-repository search did not find it. Thus its current private repository tree, commit history and GitHub Actions run logs could not be inspected. The working source for this V6 package is the V5-labelled snapshot available in the current session at `/mnt/data/prtv_v5_reference`, itself a prior generated V5 source snapshot (43 project files), not a verified checkout of the latest successful repository commit. This limitation is not silently treated as repository parity.

The snapshot's `pubspec.yaml` declared `5.0.0+10`, app ID `com.padukarezz.tvremote`, remote dependency `android_tv_remote` from Git branch `main`, and Android toolchain settings documented below.

## V5 source audit findings

1. Pairing UI declared `TextInputType.number`, `maxLength: 6`, and accepted only values where `int.tryParse(value) != null`. This rejected valid hexadecimal letters A–F even though the library documents Android TV Remote v2's code as six-digit HEX.
2. `AndroidManifest.xml` had no `TileService`; Quick Settings feature did not exist in the snapshot.
3. `MainActivity.kt` already registered discovery/network MethodChannel operations. Those handlers were preserved and the tile-add request added to the same channel.
4. `android_tv_remote` owns pairing certificates and protocol sessions. UI-level changes do not replace the remote handshake implementation.
5. Existing V5 supports one active TV session at a time; this was retained.
6. Existing Material 3 dark UI, dashboard, remote, keyboard, saved device management, favorites/history, diagnostics, and settings were retained. No broad UI rewrite was made because the source already contains those screens and the top-priority request was functional pairing/tile behavior.

## V6 changes applied

- Added `lib/src/core/pairing_code.dart` as pure validation/normalization for exactly six HEX chars. It accepts 0–9/A–F, normalizes lowercase and permits whitespace/colon/hyphen separators in pasted values. It rejects general A–Z alphabetic characters and malformed length.
- Reworked pairing dialog to show a text keyboard with character capitalization, restrict entry to HEX, support paste after normalization, show count, clear input, and disable Pairkan until valid.
- Added `test/pairing_code_test.dart` to exercise valid and invalid input cases.
- Added `PadukaRemoteTileService.kt`, Android manifest registration with `BIND_QUICK_SETTINGS_TILE`, exported service, QS_TILE action, tile label and vector icon.
- Tile opens `MainActivity`; Android 14+ uses PendingIntent overload for `startActivityAndCollapse`, earlier releases use Intent overload.
- Added API 33+ `StatusBarManager.requestAddTileService` through existing MethodChannel. Below API 33, UI explains manual Edit Tiles flow.
- Tile active/inactive indicator reflects presence of a previously saved `last_device_id`; it is explicitly not a real-time socket status.
- Increased version to `6.0.0+11`; workflow artifact uses V6 name and creates SHA-256 checksum file.

## Android manifest/resource and native setup

- Existing package/application identity retained: `com.padukarezz.tvremote`.
- Existing network permissions retained; no location, Bluetooth, camera or microphone permission added.
- New tile service is protected by system binding permission `android.permission.BIND_QUICK_SETTINGS_TILE`, is exported for System UI binding, and declares `android.service.quicksettings.action.QS_TILE`.
- QS tile API request is conditional on API 33+. TileService itself is available from API 24; API 23 has no tile service support. `Tile.contentDescription` is guarded for API 29+ and the PendingIntent launch overload is guarded for API 34+.
- Corrected the launcher fallback resource: removed the `values/ic_launcher.xml` mipmap alias that pointed at a drawable and created a real `res/mipmap/ic_launcher.xml` vector fallback. Android 8+ adaptive icon resources under `mipmap-anydpi-v26` remain. Manifest continues to reference `@mipmap/ic_launcher`. XML parsing is not equivalent to Android AAPT resource linking.

## Preserved features

Discovery, TLS pairing flow, device persistence, rename/favorite/remove/reconnect, D-pad, media, volume, keyboard, touchpad, numpad, app shortcuts, diagnostics, local device history, preferences and existing navigation.

## Toolchain and dependency risks

- JDK 17, AGP 8.9.1, Kotlin plugin 2.1.0, Gradle 8.11.1, compile/target SDK 36 and min SDK 23 are preserved from the V5-labelled snapshot. No upgrade performed because no Android toolchain was available for compatibility proof.
- `android_tv_remote` still points to moving branch `main`; `pubspec.lock` is not in the snapshot. This prevents reproducible dependency pinning. Pin a verified commit and commit the generated lockfile after CI resolves dependencies successfully.
- Release signing remains debug signing; not suitable for Google Play distribution.

## GitHub Actions

V5 workflow configuration was retained with artifact naming adjusted for V6 and SHA256 checksum generation added. No run was triggered because repository access returned 404. Last successful Actions run history was not accessible and therefore not asserted.

## Validation

Static checks are recorded in `TEST_REPORT.md`. Flutter/Dart formatter/analyzer/tests, Kotlin/Gradle compile, APK/AAB builds, APK manifest inspection and on-device integration tests could not be run in this environment because Flutter/Dart/Android SDK/Gradle CLI and a physical TV were not available.

## Required owner-side verification before calling this a stable release

1. Confirm the GitHub connector can access the intended V5 repository and compare against the latest successful commit.
2. Run CI and resolve any actual Gradle/API issues; inspect generated APK manifest for the QS TileService.
3. Test manual tile insertion on Android 10–12 and system prompt on Android 13+.
4. Test actual TV codes containing A–F, reconnect, cancelled dialog and wrong/expired code on target TVs.
5. Pin dependency SHA, commit `pubspec.lock`, create release signing configuration, privacy policy and Play Data Safety declaration before publishing.
