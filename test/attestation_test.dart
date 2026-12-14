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

  test('passes the server nonce and returns the Android token', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      received = call;
      return {
        'token': 'play-integrity-token',
        'platform': 'android',
        'timestamp': 1000,
        'metadata': {
          'packageName': 'com.example.app',
          'requestType': 'classic'
        },
      };
    });

    final result = await platform.requestAttestation(nonce: 'server-nonce');

    expect(received?.method, 'requestAttestation');
    expect(received?.arguments, {'nonce': 'server-nonce'});
    expect(result.token, 'play-integrity-token');
    expect(result.platform, 'android');
    expect(result.keyId, isNull);
    expect(result.metadata['requestType'], 'classic');
  });

  for (final code in [
    'INVALID_ARGUMENT',
    'SERVICE_UNAVAILABLE',
    'TRANSIENT_ERROR',
    'ATTESTATION_FAILED',
  ]) {
    test('Play Integrity $code surfaces as AttestationException', () async {
      messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
        throw PlatformException(code: code, message: 'Play Integrity error');
      });

      await expectLater(
        platform.requestAttestation(nonce: 'n'),
        throwsA(
            isA<AttestationException>().having((e) => e.code, 'code', code)),
      );
    });
  }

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
