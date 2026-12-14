import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_mastg_security/flutter_mastg_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelFlutterMastgSecurity();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final calls = <String>[];

  void mockNative(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      calls.add(call.method);
      return handler(call);
    });
  }

  tearDown(() async {
    mockNative((_) => true);
    await FlutterMastgSecurity.configure();
    calls.clear();
    messenger.setMockMethodCallHandler(platform.methodChannel, null);
  });

  group('overlay protection', () {
    test('enable and disable call the native methods', () async {
      mockNative((_) => true);

      expect(await FlutterMastgSecurity.enableOverlayProtection(), isTrue);
      expect(await FlutterMastgSecurity.disableOverlayProtection(), isTrue);
      expect(calls, ['enableOverlayProtection', 'disableOverlayProtection']);
    });

    test('reports failure when native returns nothing', () async {
      mockNative((_) => null);

      expect(await platform.enableOverlayProtection(), isFalse);
      expect(await platform.disableOverlayProtection(), isFalse);
    });
  });

  group('untrusted accessibility services', () {
    test('returns the package names native reports', () async {
      mockNative((_) => ['com.example.keylogger']);

      expect(
        await FlutterMastgSecurity.getUntrustedAccessibilityServices(),
        ['com.example.keylogger'],
      );
    });

    test('is empty when native returns nothing', () async {
      mockNative((_) => null);

      expect(await platform.getUntrustedAccessibilityServices(), isEmpty);
    });
  });

  group('UNTRUSTED_ACCESSIBILITY_SERVICE threat', () {
    void mockFullCheck() => mockNative((call) => switch (call.method) {
          'runFullSecurityCheck' => {
              'isSecure': true,
              'timestamp': 0,
              'threats': [
                {
                  'code': ThreatCodes.untrustedAccessibilityService,
                  'severity': 'high',
                  'blocking': false,
                  'message': 'Untrusted accessibility service enabled',
                },
              ],
            },
          _ => true,
        });

    test('does not block by default', () async {
      mockFullCheck();
      await FlutterMastgSecurity.configure();

      final status = await FlutterMastgSecurity.runSecurityCheck();

      expect(status.isSecure, isTrue);
      expect(status.threats.single.isBlocking, isFalse);
    });

    test('blocks when the config asks for it', () async {
      mockFullCheck();
      await FlutterMastgSecurity.configure(
        config:
            const SecurityConfig(blockOnUntrustedAccessibilityService: true),
      );

      final status = await FlutterMastgSecurity.runSecurityCheck();

      expect(status.isSecure, isFalse);
      expect(status.threats.single.isBlocking, isTrue);
    });

    test('quick check reports it from the service list', () async {
      mockNative((call) => switch (call.method) {
            'getUntrustedAccessibilityServices' => ['com.example.keylogger'],
            _ => false,
          });
      await FlutterMastgSecurity.configure(
        config:
            const SecurityConfig(blockOnUntrustedAccessibilityService: true),
      );

      final status = await FlutterMastgSecurity.quickSecurityCheck();

      expect(
        status.threats.map((t) => t.code),
        [ThreatCodes.untrustedAccessibilityService],
      );
      expect(status.isSecure, isFalse);
    });

    test('quick check is clean when no service is reported', () async {
      mockNative((call) => switch (call.method) {
            'getUntrustedAccessibilityServices' => <String>[],
            _ => false,
          });

      final status = await FlutterMastgSecurity.quickSecurityCheck();

      expect(status.threats, isEmpty);
    });
  });

  group('SecurityConfig.blockOnUntrustedAccessibilityService', () {
    test('is off by default and in production', () {
      expect(
        const SecurityConfig().blockOnUntrustedAccessibilityService,
        isFalse,
      );
      expect(
        SecurityConfig.production(expectedSignatures: const [])
            .blockOnUntrustedAccessibilityService,
        isFalse,
      );
    });

    test('is on in the banking and enterprise presets', () {
      expect(
        SecurityConfig.banking(expectedSignatures: const [])
            .blockOnUntrustedAccessibilityService,
        isTrue,
      );
      expect(
        SecurityConfig.enterprise(expectedSignatures: const [])
            .blockOnUntrustedAccessibilityService,
        isTrue,
      );
    });

    test('copyWith keeps or overrides it', () {
      const config = SecurityConfig(blockOnUntrustedAccessibilityService: true);

      expect(config.copyWith().blockOnUntrustedAccessibilityService, isTrue);
      expect(
        config
            .copyWith(blockOnUntrustedAccessibilityService: false)
            .blockOnUntrustedAccessibilityService,
        isFalse,
      );
    });
  });

  group('DeviceSecurityInfo', () {
    DeviceSecurityInfo infoFrom(Map<String, dynamic> map) =>
        DeviceSecurityInfo.fromMap(
            {'platform': 'android', 'timestamp': 0, ...map});

    test('reads isUntrustedAccessibilityServiceEnabled', () {
      final info = infoFrom({'isUntrustedAccessibilityServiceEnabled': true});

      expect(info.isUntrustedAccessibilityServiceEnabled, isTrue);
      expect(info.hasSecurityConcerns, isTrue);
      expect(info.toMap()['isUntrustedAccessibilityServiceEnabled'], isTrue);
    });

    test('defaults to false when native omits it', () {
      expect(infoFrom({}).isUntrustedAccessibilityServiceEnabled, isFalse);
    });
  });

  group('Android manifest', () {
    final manifest =
        File('android/src/main/AndroidManifest.xml').readAsStringSync();

    test('declares HIDE_OVERLAY_WINDOWS for setHideOverlayWindows', () {
      expect(
        manifest,
        contains(
          '<uses-permission android:name="android.permission.HIDE_OVERLAY_WINDOWS" />',
        ),
      );
    });

    // Android 11+ hides other apps' installers unless their packages are
    // visible, and the detector needs the installer of each enabled service.
    test('makes accessibility service packages visible', () {
      expect(
        manifest,
        contains(
          '<action android:name="android.accessibilityservice.AccessibilityService" />',
        ),
      );
    });
  });
}
