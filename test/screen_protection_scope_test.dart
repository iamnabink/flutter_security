import 'package:flutter/material.dart';
import 'package:flutter_mastg_security/flutter_mastg_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final channel = MethodChannelFlutterMastgSecurity().methodChannel;

  /// What the native side would be doing after the calls so far.
  late bool isProtected;

  setUp(() {
    isProtected = false;
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'enableScreenProtection') isProtected = true;
      if (call.method == 'disableScreenProtection') isProtected = false;
      return true;
    });
  });

  tearDown(() => FlutterMastgSecurity.disableScreenProtection());

  Widget scope(String name, {bool disableOnDispose = true}) =>
      ScreenProtectionScope(
        key: ValueKey(name),
        disableOnDispose: disableOnDispose,
        child: const SizedBox(),
      );

  testWidgets('protects only while it is on screen', (tester) async {
    await tester.pumpWidget(scope('a'));
    expect(isProtected, isTrue);

    await tester.pumpWidget(const SizedBox());
    expect(isProtected, isFalse);
  });

  testWidgets('replacing one protected page with another keeps protection',
      (tester) async {
    await tester.pumpWidget(scope('a'));
    await tester.pumpWidget(scope('b'));
    expect(isProtected, isTrue);

    await tester.pumpWidget(const SizedBox());
    expect(isProtected, isFalse);
  });

  testWidgets('closing a protected page keeps app-wide protection',
      (tester) async {
    await FlutterMastgSecurity.enableScreenProtection();
    await tester.pumpWidget(scope('a'));
    await tester.pumpWidget(const SizedBox());

    expect(isProtected, isTrue);
  });

  testWidgets('disableOnDispose: false leaves protection on', (tester) async {
    await tester.pumpWidget(scope('a', disableOnDispose: false));
    await tester.pumpWidget(scope('b'));
    await tester.pumpWidget(const SizedBox());

    expect(isProtected, isTrue);
  });
}
