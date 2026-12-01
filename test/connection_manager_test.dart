import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/core/app_error.dart';
import 'package:paduka_rezz_tv_remote/src/core/connection_manager.dart';
import 'package:paduka_rezz_tv_remote/src/diagnostics/diagnostics_service.dart';

void main() {
  test('starts disconnected and never claims connected', () {
    final m = ConnectionManager();
    expect(m.status, ConnectionStatus.disconnected);
  });

  test('connected only when link state is connected', () {
    final m = ConnectionManager();
    m.updateState(LinkState.connecting);
    expect(m.status, ConnectionStatus.connecting);
    m.updateState(LinkState.pairing);
    expect(m.status, ConnectionStatus.pairingRequired);
    m.recordError(classifyError(StateError('x')));
    expect(m.status, ConnectionStatus.pairingRequired);
    m.updateState(LinkState.connected);
    expect(m.status, ConnectionStatus.connectedWifi);
    expect(m.lastConnectedAt, isNotNull);
  });

  test('unexpected disconnect is logged', () {
    final m = ConnectionManager();
    m.updateState(LinkState.connected);
    m.updateState(LinkState.disconnected);
    expect(m.lastError?.code, errUnexpectedDisconnect);
  });

  test('old errors do not override a later disconnect state', () {
    final m = ConnectionManager();
    final errorTime = DateTime.now();
    m.recordError(
      AppError(
        code: errTimeout,
        category: ErrorCategory.connection,
        time: errorTime,
        message: 'Timeout',
        causes: const <String>[],
        solution: 'Coba lagi',
        retryable: true,
      ),
    );
    expect(m.status, ConnectionStatus.timeout);
    m.updateState(
      LinkState.connecting,
      now: errorTime.add(const Duration(minutes: 1)),
    );
    m.updateState(
      LinkState.disconnected,
      now: errorTime.add(const Duration(minutes: 2)),
    );
    expect(m.status, ConnectionStatus.disconnected);
  });

  test('user disconnect is not logged as error', () {
    final m = ConnectionManager();
    m.updateState(LinkState.connected);
    m.markUserDisconnect();
    m.updateState(LinkState.disconnected);
    expect(m.errors, isEmpty);
    expect(m.status, ConnectionStatus.disconnected);
  });

  test('timeout / permission / protocol errors map to honest statuses', () {
    final m = ConnectionManager();
    m.recordError(classifyError(TimeoutExceptionStub.make()));
    expect(m.status, ConnectionStatus.timeout);
    final p = ConnectionManager()
      ..recordError(classifyError(Exception('unsupported device')));
    expect(p.status, ConnectionStatus.unsupportedDevice);
  });

  test('error log is capped and zero disables retention safely', () {
    final m = ConnectionManager(maxLogEntries: 3);
    for (var i = 0; i < 10; i++) {
      m.recordError(classifyError(StateError('e$i')));
    }
    expect(m.errors.length, 3);

    final disabled = ConnectionManager(maxLogEntries: 0);
    disabled.recordError(classifyError(StateError('not retained')));
    expect(disabled.errors, isEmpty);
  });

  test('sameSubnet24 heuristic', () {
    expect(sameSubnet24('192.168.1.10', '192.168.1.15'), isTrue);
    expect(sameSubnet24('192.168.1.10', '192.168.2.15'), isFalse);
    expect(sameSubnet24('bad', '192.168.2.15'), isFalse);
    expect(sameSubnet24('192.168.1.x', '192.168.1.15'), isFalse);
    expect(sameSubnet24('2001:db8::1', '2001:db8::2'), isFalse);
  });
}

class TimeoutExceptionStub {
  static Object make() => Exception('connection timed out');
}
