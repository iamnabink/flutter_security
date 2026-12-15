import '../flutter_mastg_security_platform_interface.dart';

/// Who currently needs screen protection. The native switch is one flag for
/// the whole window, so it goes off only when nobody needs it.
abstract final class ScreenProtection {
  static bool _wholeApp = false;
  static int _pages = 0;

  static Future<bool> setWholeApp(bool enabled) {
    _wholeApp = enabled;
    return _apply();
  }

  static Future<bool> addPage() {
    _pages++;
    return _apply();
  }

  static Future<bool> removePage({required bool keepProtection}) {
    _pages--;
    if (keepProtection) _wholeApp = true;
    return _apply();
  }

  static Future<bool> _apply() {
    final platform = FlutterMastgSecurityPlatform.instance;
    return _wholeApp || _pages > 0
        ? platform.enableScreenProtection()
        : platform.disableScreenProtection();
  }
}
