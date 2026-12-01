import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../core/connection_manager.dart';

enum CheckResult { pass, warn, fail, unknown }

class DiagnosticCheck {
  const DiagnosticCheck(this.name, this.result, this.detail);
  final String name;
  final CheckResult result;
  final String detail;
}

class DeviceInfo {
  const DeviceInfo({
    this.manufacturer,
    this.model,
    this.androidRelease,
    this.sdkInt,
  });
  final String? manufacturer;
  final String? model;
  final String? androidRelease;
  final int? sdkInt;

  String get summary {
    if (manufacturer == null && model == null) return 'Tidak tersedia';
    return '${manufacturer ?? ''} ${model ?? ''}'.trim();
  }

  String get androidSummary => androidRelease == null
      ? 'Tidak tersedia'
      : 'Android $androidRelease (API ${sdkInt ?? '?'})';
}

/// One IPv4 address attached to a network interface.
class LocalAddressCandidate {
  const LocalAddressCandidate({required this.interfaceName, required this.address});

  final String interfaceName;
  final String address;
}

bool _isPrivateIpv4(List<int> bytes) {
  if (bytes.length != 4) return false;
  return bytes[0] == 10 ||
      (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) ||
      (bytes[0] == 192 && bytes[1] == 168);
}

/// Choose a likely LAN address rather than taking the first interface.
/// A subnet matching the selected TV and Wi-Fi/Ethernet interfaces are preferred.
String? selectPreferredLocalIpv4(
  Iterable<LocalAddressCandidate> candidates, {
  String? tvHost,
}) {
  final valid = <LocalAddressCandidate>[];
  for (final candidate in candidates) {
    final parsed = InternetAddress.tryParse(candidate.address);
    if (parsed == null || parsed.type != InternetAddressType.IPv4) continue;
    final bytes = parsed.rawAddress;
    if (parsed.isLoopback ||
        bytes[0] == 0 ||
        (bytes[0] == 169 && bytes[1] == 254) ||
        bytes[0] >= 224) {
      continue;
    }
    valid.add(candidate);
  }
  if (valid.isEmpty) return null;

  int score(LocalAddressCandidate candidate) {
    final name = candidate.interfaceName.toLowerCase();
    final address = InternetAddress.tryParse(candidate.address)!;
    var value = _isPrivateIpv4(address.rawAddress) ? 20 : 0;
    if (name.startsWith('wlan') || name.contains('wifi') || name.startsWith('ap')) {
      value += 50;
    } else if (name.startsWith('eth') || name.startsWith('en')) {
      value += 40;
    } else if (name.startsWith('rmnet') || name.startsWith('ccmni')) {
      value += 5;
    }
    if (tvHost != null && tvHost.trim().isNotEmpty &&
        sameSubnet24(candidate.address, tvHost.trim())) {
      value += 100;
    }
    if (RegExp(r'^(tun|tap|ppp|ipsec|wg|utun|vpn|lo)').hasMatch(name)) {
      value -= 1000;
    }
    return value;
  }

  valid.sort((a, b) {
    final byScore = score(b).compareTo(score(a));
    return byScore != 0 ? byScore : a.address.compareTo(b.address);
  });
  return valid.first.address;
}

/// True if both IPv4 addresses share the same /24 prefix. Heuristic only.
bool sameSubnet24(String a, String b) {
  final addressA = InternetAddress.tryParse(a);
  final addressB = InternetAddress.tryParse(b);
  if (addressA == null ||
      addressB == null ||
      addressA.type != InternetAddressType.IPv4 ||
      addressB.type != InternetAddressType.IPv4) {
    return false;
  }
  final bytesA = addressA.rawAddress;
  final bytesB = addressB.rawAddress;
  return bytesA[0] == bytesB[0] &&
      bytesA[1] == bytesB[1] &&
      bytesA[2] == bytesB[2];
}

/// Read-only, user-initiated checks. Nothing here is sent off the device.
class DiagnosticsService {
  DiagnosticsService({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('com.padukarezz.tvremote/discovery');

  final MethodChannel _channel;

  Future<DeviceInfo> readDeviceInfo() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('deviceInfo');
      if (map == null) return const DeviceInfo();
      final sdk = map['sdk'];
      return DeviceInfo(
        manufacturer: map['manufacturer'] is String
            ? map['manufacturer'] as String
            : null,
        model: map['model'] is String ? map['model'] as String : null,
        androidRelease: map['release'] is String
            ? map['release'] as String
            : null,
        sdkInt: sdk is num ? sdk.toInt() : null,
      );
    } on PlatformException {
      return const DeviceInfo();
    } on MissingPluginException {
      return const DeviceInfo();
    } on TypeError {
      return const DeviceInfo();
    }
  }

  Future<List<DiagnosticCheck>> run({
    required LinkState linkState,
    required String tvHost,
    Duration probeTimeout = const Duration(seconds: 3),
  }) async {
    final checks = <DiagnosticCheck>[];
    String? localIp;

    // 1. Network type and VPN transport from Android ConnectivityManager.
    try {
      final net = await _channel.invokeMapMethod<String, dynamic>(
        'networkStatus',
      );
      if (net == null) {
        checks.add(
          const DiagnosticCheck(
            'Jaringan Android',
            CheckResult.unknown,
            'Tidak tersedia',
          ),
        );
      } else if (net['connected'] != true) {
        checks.add(
          const DiagnosticCheck(
            'Jaringan Android',
            CheckResult.fail,
            'Tidak ada jaringan aktif (E-NET-01)',
          ),
        );
      } else if (net['wifi'] == true || net['ethernet'] == true) {
        checks.add(
          DiagnosticCheck(
            'Jaringan Android',
            CheckResult.pass,
            net['wifi'] == true ? 'Wi-Fi aktif' : 'Ethernet aktif',
          ),
        );
      } else {
        checks.add(
          const DiagnosticCheck(
            'Jaringan Android',
            CheckResult.warn,
            'Jaringan aktif bukan Wi-Fi/Ethernet; TV harus berada di LAN yang sama',
          ),
        );
      }

      final Object? vpnValue = net?['vpn'];
      final bool? vpnActive = vpnValue is bool ? vpnValue : null;
      if (vpnActive == true) {
        checks.add(
          const DiagnosticCheck(
            'VPN / tunnel',
            CheckResult.warn,
            'VPN aktif dapat membatasi mDNS dan akses ke perangkat di jaringan lokal.',
          ),
        );
      } else if (vpnActive == false) {
        checks.add(
          const DiagnosticCheck(
            'VPN / tunnel',
            CheckResult.pass,
            'Tidak ada VPN aktif pada jaringan utama.',
          ),
        );
      } else {
        checks.add(
          const DiagnosticCheck(
            'VPN / tunnel',
            CheckResult.unknown,
            'Status VPN tidak tersedia pada perangkat ini.',
          ),
        );
      }
    } on PlatformException catch (e) {
      checks.add(
        DiagnosticCheck(
          'Jaringan Android',
          CheckResult.unknown,
          'Tidak dapat dibaca (${e.code})',
        ),
      );
      checks.add(
        const DiagnosticCheck(
          'VPN / tunnel',
          CheckResult.unknown,
          'Status VPN tidak tersedia pada perangkat ini.',
        ),
      );
    } on MissingPluginException {
      checks.add(
        const DiagnosticCheck(
          'Jaringan Android',
          CheckResult.unknown,
          'Tidak tersedia',
        ),
      );
      checks.add(
        const DiagnosticCheck(
          'VPN / tunnel',
          CheckResult.unknown,
          'Status VPN tidak tersedia pada perangkat ini.',
        ),
      );
    } catch (_) {
      checks.add(
        const DiagnosticCheck(
          'Jaringan Android',
          CheckResult.unknown,
          'Informasi jaringan tidak dapat dibaca',
        ),
      );
      checks.add(
        const DiagnosticCheck(
          'VPN / tunnel',
          CheckResult.unknown,
          'Status VPN tidak tersedia pada perangkat ini.',
        ),
      );
    }

    // 2. Local IPv4 address.
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      final candidates = <LocalAddressCandidate>[
        for (final iface in interfaces)
          for (final address in iface.addresses)
            LocalAddressCandidate(
              interfaceName: iface.name,
              address: address.address,
            ),
      ];
      localIp = selectPreferredLocalIpv4(candidates, tvHost: tvHost);
      checks.add(
        localIp == null
            ? const DiagnosticCheck(
                'Alamat IP HP',
                CheckResult.fail,
                'Tidak ada alamat IPv4 lokal',
              )
            : DiagnosticCheck('Alamat IP HP', CheckResult.pass, localIp),
      );
    } on SocketException catch (e) {
      checks.add(
        DiagnosticCheck('Alamat IP HP', CheckResult.unknown, e.message),
      );
    } catch (_) {
      checks.add(
        const DiagnosticCheck(
          'Alamat IP HP',
          CheckResult.unknown,
          'Alamat IP lokal tidak dapat dibaca',
        ),
      );
    }

    // 3. Same subnet as TV (heuristic).
    if (tvHost.isNotEmpty && localIp != null) {
      final same = sameSubnet24(localIp, tvHost);
      checks.add(
        DiagnosticCheck(
          'Jaringan sama dengan TV',
          same ? CheckResult.pass : CheckResult.warn,
          same
              ? 'Prefiks /24 sama'
              : 'Prefiks berbeda (perkiraan /24, bisa saja tetap satu jaringan)',
        ),
      );
    }

    // 4. TV reachability: one short TCP connect to the remote port of the
    // device the user already selected. No scanning of other hosts.
    if (tvHost.isEmpty) {
      checks.add(
        const DiagnosticCheck(
          'Jangkauan TV',
          CheckResult.unknown,
          'Belum ada TV dipilih',
        ),
      );
    } else {
      Socket? socket;
      try {
        socket = await Socket.connect(
          tvHost.trim(),
          6466,
          timeout: probeTimeout,
        );
        checks.add(
          DiagnosticCheck(
            'Jangkauan TV',
            CheckResult.pass,
            '${tvHost.trim()}:6466 merespons',
          ),
        );
      } on TimeoutException {
        checks.add(
          DiagnosticCheck(
            'Jangkauan TV',
            CheckResult.fail,
            '${tvHost.trim()}:6466 timeout (E-CON-01)',
          ),
        );
      } on SocketException catch (e) {
        checks.add(
          DiagnosticCheck(
            'Jangkauan TV',
            CheckResult.fail,
            '${tvHost.trim()}:6466 tidak terjangkau: ${e.osError?.message ?? e.message} (E-NET-02)',
          ),
        );
      } catch (_) {
        checks.add(
          const DiagnosticCheck(
            'Jangkauan TV',
            CheckResult.unknown,
            'Alamat atau jalur koneksi TV tidak dapat diperiksa',
          ),
        );
      } finally {
        socket?.destroy();
      }
    }

    // 5. Link state, reported exactly as known.
    checks.add(
      DiagnosticCheck(
        'Status sesi remote',
        linkState == LinkState.connected ? CheckResult.pass : CheckResult.warn,
        linkState.name,
      ),
    );

    // 6. Honest "not applicable / not implemented".
    checks.add(
      const DiagnosticCheck(
        'Izin Android',
        CheckResult.pass,
        'Hanya izin jaringan standar yang dipakai (tidak ada izin berbahaya)',
      ),
    );
    checks.add(
      const DiagnosticCheck(
        'Bluetooth',
        CheckResult.unknown,
        'Belum didukung di versi ini',
      ),
    );
    return checks;
  }
}
