import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/core/connection_manager.dart';
import 'package:paduka_rezz_tv_remote/src/diagnostics/diagnostics_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.padukarezz.tvremote/discovery');
  final service = DiagnosticsService(channel: channel);

  tearDown(() {
    channel.setMockMethodCallHandler(null);
  });

  test('device information tolerates an unavailable native channel', () async {
    final info = await service.readDeviceInfo();
    expect(info.summary, 'Tidak tersedia');
    expect(info.androidSummary, 'Tidak tersedia');
  });

  test(
    'diagnostics reports selected connection state and unsupported Bluetooth',
    () async {
      channel.setMockMethodCallHandler((call) async {
        if (call.method == 'networkStatus') {
          return <String, Object>{
            'connected': true,
            'wifi': true,
            'cellular': false,
            'ethernet': false,
            'validated': true,
          };
        }
        return null;
      });

      final checks = await service.run(
        linkState: LinkState.connected,
        tvHost: '',
      );

      expect(
        checks.any(
          (check) =>
              check.name == 'Jaringan Android' &&
              check.result == CheckResult.pass,
        ),
        isTrue,
      );
      expect(
        checks.any(
          (check) =>
              check.name == 'Status sesi remote' &&
              check.result == CheckResult.pass,
        ),
        isTrue,
      );
      expect(
        checks.any(
          (check) =>
              check.name == 'Bluetooth' && check.result == CheckResult.unknown,
        ),
        isTrue,
      );
    },
  );

  test('VPN status is surfaced as a local discovery warning', () async {
    channel.setMockMethodCallHandler((call) async {
      if (call.method == 'networkStatus') {
        return <String, Object>{
          'connected': true,
          'wifi': true,
          'cellular': false,
          'ethernet': false,
          'vpn': true,
          'validated': true,
        };
      }
      return null;
    });

    final checks = await service.run(
      linkState: LinkState.disconnected,
      tvHost: '',
    );
    expect(
      checks.any((check) =>
          check.name == 'VPN / tunnel' && check.result == CheckResult.warn),
      isTrue,
    );
  });

  test('local IPv4 selection prefers matching Wi-Fi over VPN tunnel', () {
    final selected = selectPreferredLocalIpv4(
      const <LocalAddressCandidate>[
        LocalAddressCandidate(interfaceName: 'tun0', address: '10.8.0.2'),
        LocalAddressCandidate(interfaceName: 'wlan0', address: '192.168.1.23'),
        LocalAddressCandidate(interfaceName: 'rmnet_data0', address: '10.120.4.8'),
      ],
      tvHost: '192.168.1.45',
    );
    expect(selected, '192.168.1.23');
  });

  test('local IPv4 selection rejects loopback and link-local addresses', () {
    final selected = selectPreferredLocalIpv4(
      const <LocalAddressCandidate>[
        LocalAddressCandidate(interfaceName: 'lo', address: '127.0.0.1'),
        LocalAddressCandidate(interfaceName: 'wlan0', address: '169.254.2.3'),
        LocalAddressCandidate(interfaceName: 'eth0', address: '192.168.5.8'),
      ],
    );
    expect(selected, '192.168.5.8');
  });

  test('diagnostics distinguishes a missing selected TV', () async {
    channel.setMockMethodCallHandler((call) async => null);

    final checks = await service.run(
      linkState: LinkState.disconnected,
      tvHost: '',
    );

    expect(
      checks.any(
        (check) =>
            check.name == 'Jangkauan TV' &&
            check.result == CheckResult.unknown &&
            check.detail == 'Belum ada TV dipilih',
      ),
      isTrue,
    );
  });
}
