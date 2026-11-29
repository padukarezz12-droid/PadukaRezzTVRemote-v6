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

    // 1. Network type from Android (ConnectivityManager).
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
            'Hanya data seluler aktif; TV butuh Wi-Fi yang sama',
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
    } on MissingPluginException {
      checks.add(
        const DiagnosticCheck(
          'Jaringan Android',
          CheckResult.unknown,
          'Tidak tersedia',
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
    }

    // 2. Local IPv4 address.
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && localIp == null) localIp = addr.address;
        }
      }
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
