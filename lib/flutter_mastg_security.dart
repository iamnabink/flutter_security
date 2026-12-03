/// Flutter MASTG Security - Production-grade multi-layer app security for Flutter
///
/// Features:
/// - 🛡️ Play Integrity API (Android) & App Attest (iOS)
/// - 🔐 SSL Certificate Pinning
/// - 🚫 Root/Jailbreak Detection
/// - 🔍 Emulator/Simulator Detection
/// - 🐛 Anti-Debugging Protection
/// - 🪝 Hooking Framework Detection (Frida, Xposed)
/// - 🔑 String Encryption
/// - 📱 Signature Verification
///
/// Quick Start:
/// ```dart
/// import 'package:flutter_mastg_security/flutter_mastg_security.dart';
///
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///
///   // Configure the plugin
///   await FlutterMastgSecurity.configure(
///     cloudProjectNumber: 123456789, // Android Play Integrity
///   );
///
///   // Run security check
///   final status = await FlutterMastgSecurity.runSecurityCheck();
///
///   if (status.isSecure) {
///     runApp(MyApp());
///   } else {
///     runApp(SecurityBlockedApp(threats: status.threats));
///   }
/// }
/// ```
library;

// Main API
export 'src/flutter_mastg_security.dart';
export 'src/flutter_mastg_security_platform_interface.dart';
export 'src/flutter_mastg_security_method_channel.dart';

// Models
export 'src/models/security_status.dart';
export 'src/models/security_threat.dart';
export 'src/models/device_security_info.dart';
export 'src/models/attestation_result.dart';
export 'src/models/security_config.dart';

// Protection
export 'src/protection/ssl_pinning.dart';
export 'src/protection/string_encryption.dart';

// Widgets
export 'src/widgets/security_gate.dart';
export 'src/widgets/screen_protection_scope.dart';
