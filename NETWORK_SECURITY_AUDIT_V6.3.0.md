# Network and Android Permission Audit — V6.3.0+14

## Existing Android permissions

`android/app/src/main/AndroidManifest.xml` contains only:

- `INTERNET`
- `ACCESS_NETWORK_STATE`
- `ACCESS_WIFI_STATE`
- `CHANGE_WIFI_MULTICAST_STATE`

No location, camera, microphone, Bluetooth, contacts, SMS, or broad storage permission is added. Wi-Fi discovery uses the existing multicast lock channel and is invoked only when the user starts discovery.

## Network behavior

- TV discovery is local-network-only and uses the existing `android_tv_remote` dependency.
- The app opens a connection only to the TV selected by the user or a saved device that the user configured for reconnect.
- Diagnostics probe only the currently selected TV address on TCP port 6466 (the Remote v2 control channel); they do not sweep the LAN or scan arbitrary hosts.
- The Android TV Remote v2 pairing service uses TCP 6467 and the command/control service uses TCP 6466. See the implementation references in the protocol documentation: https://github.com/sonalder-darlene/libremote-android-tv/blob/main/PROTOCOL.md and https://github.com/n3o2345/GoogleTV-Driver-v2.0.
- Pairing certificates remain managed by the existing remote library in app-private storage. This app's own favorites/history records contain only device metadata.
- The VPN warning is advisory. It does not disable VPN, alter routing, or prevent a discovery attempt.

## Data and diagnostics

- Favorites and connection history are stored locally with SharedPreferences.
- The history is capped at 25 entries; display metadata is bounded before persistence and when parsed.
- Diagnostic reports can include the selected TV's name/IP and local network details. The app copies a report only after the user taps the copy action; review it before sharing because it may identify a local device.
- No network telemetry or remote upload is introduced by V6.3.0.

## Known constraints

- Interface-name scoring and `/24` subnet comparison are heuristic. Android OEMs, VPN providers, guest networks, hotspot isolation and non-/24 masks may behave differently.
- A Wi-Fi interface and a VPN can both be active; status and IP scoring improve diagnostics but cannot override the operating system's route table.
- The app supports one active TV session at a time through the existing library.
