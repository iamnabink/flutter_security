import 'package:flutter_mastg_security/flutter_mastg_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DeviceSecurityInfo infoFrom(String? installSource) =>
      DeviceSecurityInfo.fromMap({
        'platform': 'ios',
        'installSource': installSource,
        'timestamp': 0,
      });

  group('isOfficialInstall', () {
    for (final source in ['com.android.vending', 'appstore', 'testflight']) {
      test('is true for $source', () {
        expect(infoFrom(source).isOfficialInstall, isTrue);
      });
    }

    for (final source in ['simulator', 'sideloaded', 'unknown', null]) {
      test('is false for $source', () {
        expect(infoFrom(source).isOfficialInstall, isFalse);
      });
    }
  });
}
