import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/app_info.dart';

void main() {
  test('app identity stays stable', () {
    expect(appName, 'Paduka Rezz TV Remote');
    expect(appVersionLabel, '$appVersion+$appBuildNumber');
  });
}
