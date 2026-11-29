import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/core/app_error.dart';

void main() {
  test('TimeoutException -> E-CON-01', () {
    final e = classifyError(TimeoutException('x'));
    expect(e.code, errTimeout);
    expect(e.category, ErrorCategory.connection);
    expect(e.retryable, isTrue);
  });

  test('Handshake/TLS -> E-AUTH-01', () {
    expect(classifyError(const HandshakeException('bad')).code, errAuthFailed);
    expect(classifyError(const TlsException('bad')).code, errAuthFailed);
  });

  test('SocketException network down -> E-NET-01', () {
    final e = classifyError(
      const SocketException(
        'x',
        osError: OSError('Network is unreachable', 101),
      ),
    );
    expect(e.code, errNetworkUnavailable);
  });

  test('SocketException refused -> E-NET-02', () {
    final e = classifyError(
      const SocketException('x', osError: OSError('Connection refused', 111)),
    );
    expect(e.code, errTvUnreachable);
  });

  test('SocketException permission -> E-PERM-01 and not retryable', () {
    final e = classifyError(
      const SocketException(
        'x',
        osError: OSError('Operation not permitted', 1),
      ),
    );
    expect(e.code, errPermissionDenied);
    expect(e.retryable, isFalse);
  });

  test('pairing text -> E-PAIR-01', () {
    expect(classifyError(Exception('Pairing failed')).code, errPairingFailed);
  });

  test('PlatformException -> E-INT-01, unknown -> E-INT-99', () {
    expect(classifyError(PlatformException(code: 'x')).code, errPlatform);
    expect(classifyError(StateError('boom')).code, errUnknown);
  });

  test('technical text hides common secret formats and is truncated', () {
    final out = sanitizeTechnical(
      'failed pairing code=123456 token: xyz Authorization: Bearer abc.def ${'a' * 500}',
    );
    expect(out.contains('123456'), isFalse);
    expect(out.contains('xyz'), isFalse);
    expect(out.contains('abc.def'), isFalse);
    expect(out.length, lessThanOrEqualTo(241));
    expect(sanitizeTechnical('secret=hidden', maxLength: 0), isEmpty);
  });

  test('time can be injected', () {
    final t = DateTime(2026, 11, 29, 10);
    expect(classifyError(StateError('x'), now: t).time, t);
  });
}
