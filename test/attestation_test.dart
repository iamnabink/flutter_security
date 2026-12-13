import 'package:flutter/services.dart';
import 'package:flutter_mastg_security/flutter_mastg_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelFlutterMastgSecurity();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(platform.methodChannel, null);
  });

  test('unsupported platform attestation fails closed', () async {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      throw PlatformException(code: 'UNSUPPORTED', message: 'not implemented');
    });

    await expectLater(
      platform.requestAttestation(nonce: 'n'),
      throwsA(
        isA<AttestationException>()
            .having((e) => e.code, 'code', 'UNSUPPORTED'),
      ),
    );
  });

  test('missing attestation result fails closed', () async {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      return null;
    });

    await expectLater(
      platform.requestAttestation(nonce: 'n'),
      throwsA(
        isA<AttestationException>()
            .having((e) => e.code, 'code', 'NULL_RESULT'),
      ),
    );
  });
}
