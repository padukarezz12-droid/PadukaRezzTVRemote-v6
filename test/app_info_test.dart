import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/app_info.dart';

void main() {
  group('App release metadata', () {
    test('uses the V6.2.0 release version', () {
      expect(appName, 'Paduka Rezz TV Remote');
      expect(appVersion, '6.2.0');
      expect(appBuildNumber, 13);
      expect(appVersionLabel, '6.2.0+13');
    });
  });
}
