# Feature Audit — Paduka Rezz TV Remote V6.3.0+14

| Area | Source reviewed | V6.3.0 update / outcome | Validation |
|---|---|---|---|
| Startup and app shell | `lib/main.dart`, `lib/src/app.dart`, `lib/src/app_info.dart` | Preserved startup initialization/error screen, Material 3 theme, app ID; bumped metadata to 6.3.0+14 | Existing app widget/version tests; CI analyzer/build required |
| TV discovery | `remote_home.dart`, `MainActivity.kt` | Kept user-triggered discovery and multicast lock release in `finally`; added VPN status advisory and contextual no-results text | Physical LAN/VPN test still required |
| Pairing | `pairing_code.dart`, pairing dialog, `android_tv_remote` lock | Retained six-character hexadecimal validation, TLS pairing and library-managed private credentials | Pairing unit tests retained; physical TV test required |
| Connection and reconnect | `connection_manager.dart`, `remote_home.dart` | Kept timeout disconnect and retry flow; stale errors no longer mask a newer disconnected state; Device Center reconnect added | Connection manager tests + Device Center widget test |
| D-pad and remote commands | remote tab and components | Existing directional, OK, Back, Home, Menu, Power, channel, media and volume commands preserved | Physical TV test required |
| Touchpad and number pad | `remote_home_components.dart`, remote tab | Existing swipe and numeric input controls preserved | Physical TV test required |
| Keyboard | `keyboard_text_patch.dart`, keyboard tab | Existing serialized text write queue, live/manual send, Backspace and code-point patch behavior preserved | Keyboard text patch tests retained; TV input test required |
| TV apps | apps tab and app launch handler | Existing app shortcuts preserved; app availability remains TV-dependent | Physical TV/app support test required |
| Saved devices | `core/device_manager.dart`, saved-device sheet | Added name/IP search and All/Favorites filters; retained rename, reconnect, favorite and remove; bounded and hardened metadata | Device store tests + CI |
| Device Center | `device_center_page.dart`, `remote_home_device_center.dart` | Added reconnect action and live scan state; existing quick-key dispatch remains connection-gated | Widget tests |
| Diagnostics | `diagnostics_service.dart`, `diagnostics_page.dart`, native `networkStatus` | Added VPN warning and better local IPv4 selection; remote port check stays limited to the already selected TV | Pure selector tests + diagnostics tests; physical network validation required |
| Settings | `app_settings.dart`, settings sheet | Retained theme, accent, sound, haptic, live keyboard, auto reconnect and timeout preferences; guarded writes and showed persistence warning | Settings tests retained; storage failure integration test recommended |
| Android native | `AndroidManifest.xml`, `MainActivity.kt`, `PadukaRemoteTileService.kt` | Preserved Quick Settings Tile and multicast handling; exposed VPN transport in existing network channel; no new permission | Kotlin/Gradle CI compile and phone test required |
| Build/release | `pubspec.yaml`, `pubspec.lock`, Gradle wrapper, workflow | Version bumped; lockfile and toolchain unchanged; workflow builds APK/AAB/checksums and full-source ZIP | GitHub Actions required; not run in packaging environment |

## Global compatibility invariants

- Package/application ID: `com.padukarezz.tvremote`.
- No replacement of the existing Android TV Remote v2 transport or pairing certificate store.
- Existing preference keys are retained: `auto_reconnect`, `haptics_enabled`, `live_keyboard`, and the versioned app settings keys.
- No cloud backend, account, ADB dependency, screen mirroring, location, microphone, camera, or Bluetooth permission was added.
- `pubspec.lock` is retained; no package was added for this upgrade.

## Honest limitations

This audit is a static/source review. Flutter/Dart SDK, Android SDK and a physical TV are unavailable in the packaging environment. It is not a substitute for GitHub Actions results or real-TV discovery, pairing, and command testing.
