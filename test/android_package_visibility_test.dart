import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Android 11+ hides any app that isn't under `<queries>`, so a detector that
/// looks up an undeclared package silently never finds it.
void main() {
  const main = 'android/src/main';
  const security = '$main/kotlin/com/iamnabink/mastg_security/security';

  final manifest = File('$main/AndroidManifest.xml').readAsStringSync();
  final declared = RegExp('<package android:name="([^"]+)"')
      .allMatches(manifest)
      .map((m) => m.group(1)!)
      .toList();

  /// Package names in the given function of a detector.
  Set<String> lookedUp(String file, String function) {
    final source = File('$security/$file').readAsStringSync();
    final start = source.indexOf('fun $function(');
    expect(start, isNonNegative, reason: '$file has no $function()');
    final end = source.indexOf(RegExp(r'\n    (private )?fun '), start + 4);
    final body = source.substring(start, end == -1 ? source.length : end);
    return RegExp(r'"([a-z][a-z0-9_]*(?:\.[a-zA-Z0-9_]+)+)"')
        .allMatches(body)
        .map((m) => m.group(1)!)
        .toSet();
  }

  const lookups = {
    'RootDetector.kt': ['checkRootApps', 'checkKernelSU', 'checkRootCloaking'],
    'ProxyDetector.kt': ['checkProxyAppsInstalled', 'checkMitmToolsInstalled'],
    'EmulatorDetector.kt': ['checkEmulatorPackages'],
  };

  for (final MapEntry(key: file, value: functions) in lookups.entries) {
    for (final function in functions) {
      test('every package $file $function() looks up is in <queries>', () {
        final packages = lookedUp(file, function);
        expect(packages, isNotEmpty);
        expect(packages.difference(declared.toSet()), isEmpty);
      });
    }
  }

  test('<queries> has no duplicate packages', () {
    expect(declared.toSet(), hasLength(declared.length));
  });
}
