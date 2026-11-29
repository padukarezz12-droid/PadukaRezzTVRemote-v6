import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/core/pairing_code.dart';

void main() {
  group('PairingCode', () {
    test('accepts six hexadecimal digits', () {
      expect(PairingCode.isValid('A1B2C3'), isTrue);
      expect(PairingCode.isValid('09AF12'), isTrue);
      expect(PairingCode.isValid('123456'), isTrue);
    });

    test('normalizes lowercase and strips pasted separators', () {
      expect(PairingCode.normalize('a1-b2 c3'), 'A1B2C3');
      expect(PairingCode.isValid('a1-b2 c3'), isTrue);
      expect(PairingCode.isValid('abcdef'), isTrue);
    });

    test('rejects letters outside hexadecimal alphabet', () {
      expect(PairingCode.isValid('A1B2G3'), isFalse);
      expect(PairingCode.isValid('A1B2G34'), isFalse);
      expect(PairingCode.isValid('XYZABC'), isFalse);
    });

    test('rejects empty, short, and overlong values', () {
      expect(PairingCode.isValid(''), isFalse);
      expect(PairingCode.isValid('12345'), isFalse);
      expect(PairingCode.isValid('1234567'), isFalse);
    });
  });
}
