import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_mastg_security_example/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Emulators and simulators raise non-blocking threats, so SecurityGate
  // shows its warning screen first.
  Future<void> openDashboard(WidgetTester tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    final proceed = find.text('Continue Anyway');
    if (proceed.evaluate().isNotEmpty) {
      await tester.tap(proceed);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }
  }

  Future<void> openActions(WidgetTester tester) async {
    await openDashboard(tester);
    await tester.scrollUntilVisible(
      find.text('Request Attestation'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('security dashboard loads with check results', (tester) async {
    await openDashboard(tester);
    expect(find.text('Flutter MASTG Security'), findsOneWidget);
    expect(find.text('Verifying security...'), findsNothing);

    // A simulator build has no store receipt and must not look official.
    if (Platform.isIOS) {
      await tester.scrollUntilVisible(find.text('Install Source'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('simulator'), findsOneWidget);
      expect(find.text('appstore'), findsNothing);
    }
  });

  testWidgets('attestation returns a token or fails with a mapped code',
      (tester) async {
    await openActions(tester);
    await tester.tap(find.text('Request Attestation'));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    if (Platform.isAndroid) {
      // With Play services, even a sideloaded build gets a token (its
      // verdict says the app is unrecognized); without them it must fail.
      final gotToken = find.text('Attestation token').evaluate().isNotEmpty;
      final failed = find.text('Attestation failed').evaluate().isNotEmpty;
      expect(gotToken != failed, isTrue);
      expect(find.textContaining('UNSUPPORTED'), findsNothing);
    } else {
      // The iOS simulator has no App Attest and must not hand back a token.
      expect(find.text('Attestation failed'), findsOneWidget);
      expect(find.text('Attestation token'), findsNothing);
    }
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();
  });

  testWidgets('screen protection can be turned on and off', (tester) async {
    await openActions(tester);
    final toggle = find.byKey(const Key('screenProtectionSwitch'));
    await tester.scrollUntilVisible(toggle, 200,
        scrollable: find.byType(Scrollable).first);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
  });

  testWidgets('overlay protection can be turned on and off', (tester) async {
    await openActions(tester);
    final toggle = find.byKey(const Key('overlayProtectionSwitch'));
    await tester.scrollUntilVisible(toggle, 200,
        scrollable: find.byType(Scrollable).first);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
  });

  testWidgets('a clean device has no untrusted accessibility service',
      (tester) async {
    await openActions(tester);
    final button = find.text('Untrusted Accessibility Services');
    await tester.scrollUntilVisible(button, 200,
        scrollable: find.byType(Scrollable).first);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('None found'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();
  });
}
