# Flutter MASTG Security

Multi-layer runtime security for Flutter apps, aligned with OWASP
[MASVS](https://mas.owasp.org/MASVS/) / [MASTG](https://mas.owasp.org/MASTG/)
(mainly MASVS-RESILIENCE and MASVS-NETWORK).

[![pub package](https://img.shields.io/pub/v/flutter_mastg_security.svg)](https://pub.dev/packages/flutter_mastg_security)
[![pub points](https://img.shields.io/pub/points/flutter_mastg_security)](https://pub.dev/packages/flutter_mastg_security/score)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

> **On-device checks are defense in depth, not proof.** A determined attacker
> can bypass any client-side check. Keep authorization, limits and transaction
> validation on your server, and verify attestation tokens server-side.

## Features

| Feature | Description | Android | iOS |
|---------|-------------|---------|-----|
| **Attestation** | App Attest (iOS); Play Integrity planned ([PRs welcome](#contributing)) | ⏳ | ✅ |
| **Root/Jailbreak Detection** | Multi-layer detection (Magisk, KernelSU, Cydia, etc.) | ✅ | ✅ |
| **Emulator Detection** | Simulator/Emulator detection with scoring | ✅ | ✅ |
| **Debugger Detection** | Anti-debugging (JDWP, ptrace, LLDB) | ✅ | ✅ |
| **Hooking Detection** | Frida, Xposed, LSPosed, Substrate | ✅ | ✅ |
| **Proxy Detection** | HTTP proxy & MITM tool detection | ✅ | ✅ |
| **VPN Detection** | VPN connection detection | ✅ | ✅ |
| **Signature Verification** | App tampering detection | ✅ | via App Attest |
| **Developer Options / ADB** | Developer mode and USB debugging signals | ✅ | - |
| **SSL Pinning** | SPKI pinning checked on every TLS handshake | ✅ | ✅ |
| **Screen Protection** | Block screenshots/recording, detect screen capture | ✅ | ✅ |
| **Overlay Protection** | Hide overlays, drop obscured taps, restrict accessibility, detect untrusted accessibility services | ✅ | n/a |
| **String Obfuscation** | Hide literals from static string dumps (not encryption) | ✅ | ✅ |
| **Native Security** | C/C++ security layer | ✅ | - |

⏳ Android `requestAttestation` currently throws `AttestationException`
with code `UNSUPPORTED` until Play Integrity is wired. Pull requests are
welcome: fork [the repo](https://github.com/iamnabink/flutter_security), keep
the `requestAttestation(nonce:)` API, map Play Integrity errors to
`AttestationException` codes, add tests, and test on a build installed from a
Play testing track (Play doesn't recognize sideloaded builds).

## Table of Contents

- [How It Works](#how-it-works)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Configuration](#configuration)
- [Platform Setup](#platform-setup)
- [API Reference](#api-reference)
- [Screen Protection](#screen-protection)
- [Overlay Protection](#overlay-protection)
- [Security Features](#security-features)
- [Examples](#examples)
- [Threat Codes](#threat-codes)

---

## How It Works

```text
                 Your Flutter app
   FlutterMastgSecurity.*  ·  SecurityGate  ·  ScreenProtectionScope
                         │
┌────────────────────────▼─────────────────────────────────────┐
│ Dart (lib/)                                                  │
│  • SecurityConfig decides which threats block (isSecure)     │
│  • SSL pinning: PinnedHttpOverrides, pure Dart, checked on   │
│    every TLS handshake                                       │
│  • MethodChannel …/security · EventChannel …/screen_capture  │
└──────────────┬───────────────────────────────┬───────────────┘
               │                               │
┌──────────────▼────────────────┐ ┌────────────▼────────────────┐
│ Android (Kotlin)              │ │ iOS (Swift)                 │
│  Root, emulator, debugger,    │ │  Jailbreak, simulator,      │
│  hooking, proxy, VPN,         │ │  debugger, hooking (Frida), │
│  developer options/ADB,       │ │  proxy, VPN, install source │
│  accessibility services,      │ │  Screen capture mask        │
│  install source, signature    │ │  App Attest                 │
│  FLAG_SECURE, overlay guard   │ │                             │
│        │ JNI                  │ │                             │
│  C layer: root, emulator,     │ │                             │
│  debugger, hooking, proxy,    │ │                             │
│  VPN                          │ │                             │
└───────────────────────────────┘ └──────────────┬──────────────┘
                                                 │ attestation token
                                       ┌─────────▼─────────┐
                                       │    Your server    │
                                       │ verifies, decides │
                                       └───────────────────┘
```

Flow of a security check:

1. `configure(config: ...)` stores your `SecurityConfig` (once, at startup).
2. `runSecurityCheck()` asks the native side, which runs every detector
   (Android: Kotlin plus the C layer, harder to hook from Java) and returns
   the raw signals and threats.
3. The Dart side applies your `SecurityConfig` to each threat to decide
   whether it blocks, and sets `isSecure`.
4. `SecurityGate` (or your own code) shows the app or a blocked screen.

Protections such as screen and overlay protection change the app's window
directly. Attestation is the only part that leaves the device: the token goes
to your server, which decides.

Every local check runs on a device the attacker may control, so treat them as
layers that raise the cost of an attack. Money, accounts and permissions must
still be enforced on the server.

---

## Installation

Add to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_mastg_security: ^1.2.0
```

Or run:
```bash
flutter pub add flutter_mastg_security
```

Requirements: Android `minSdk` 21, iOS 14.0. iOS supports both CocoaPods and
Swift Package Manager.

---

## Quick Start

### Basic Setup

```dart
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_mastg_security/flutter_mastg_security.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure Flutter MASTG Security
  await FlutterMastgSecurity.configure(
    config: kDebugMode
        ? SecurityConfig.development()  // Permissive for testing
        : SecurityConfig.production(    // Strict for release
            expectedSignatures: ['YOUR_SHA256_SIGNATURE'],
          ),
  );

  runApp(const MyApp());
}
```

### Using SecurityGate Widget

The easiest way to protect your app:

```dart
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: SecurityGate(
        // Called when security check fails (blocking threats detected)
        onSecurityCheckFailed: (status) {
          debugPrint('Threats: ${status.threats}');
        },
        // Called when security check passes
        onSecurityCheckPassed: (status) {
          debugPrint('Security OK');
        },
        // Custom loading widget (optional)
        loadingWidget: const CircularProgressIndicator(),
        // Your app content
        child: const HomePage(),
      ),
    );
  }
}
```

### Manual Security Check

For more control over security handling:

```dart
Future<void> checkSecurity() async {
  final status = await FlutterMastgSecurity.runSecurityCheck();

  if (status.isSecure) {
    // All clear - proceed with app
    navigateToHome();
  } else {
    // Handle threats
    for (final threat in status.threats) {
      debugPrint('${threat.code}: ${threat.message} (blocking: ${threat.isBlocking})');
    }

    if (status.shouldBlock) {
      showBlockedScreen();
    }
  }
}
```

---

## Configuration

### SecurityConfig

`SecurityConfig` controls which security checks block the app vs. just warn.

#### Development Configuration (Permissive)

For development and testing - all checks pass, nothing blocks:

```dart
await FlutterMastgSecurity.configure(
  config: SecurityConfig.development(),
);
```

This is equivalent to:
```dart
SecurityConfig(
  allowRootedDevices: true,    // Don't block rooted devices
  allowEmulators: true,        // Don't block emulators
  allowDebugMode: true,        // Don't block debug builds
  blockOnHooking: false,       // Don't block Frida/Xposed
  blockOnDebugger: false,      // Don't block debugger
  blockOnProxy: false,         // Don't block proxy
  blockOnVpn: false,           // Don't block VPN
  blockOnDeveloperOptions: false, // Don't block developer options
  blockOnAdb: false,           // Don't block USB debugging
)
```

#### Production Configuration (Strict)

For release builds - maximum security:

```dart
await FlutterMastgSecurity.configure(
  config: SecurityConfig.production(
    expectedSignatures: ['YOUR_SHA256_SIGNATURE'],
    blockOnProxy: true,   // Block MITM attacks
    blockOnVpn: false,    // Allow VPN (optional)
    blockOnDeveloperOptions: false, // Optional
    blockOnAdb: false,    // Optional (set true for high-security)
  ),
);
```

#### Policy Presets (Recommended)

Use opinionated presets to reduce misconfiguration risk:

```dart
// Banking / fintech: strictest defaults
final banking = SecurityConfig.banking(
  expectedSignatures: ['YOUR_SHA256_SIGNATURE'],
);

// Consumer app: balanced security vs. user friction
final consumer = SecurityConfig.consumer(
  expectedSignatures: ['YOUR_SHA256_SIGNATURE'],
);

// Enterprise / managed fleets: strict, VPN-aware posture
final enterprise = SecurityConfig.enterprise(
  expectedSignatures: ['YOUR_SHA256_SIGNATURE'],
);
```

Preset summary:
- `banking`: blocks root/emulator/debugger/hooking/proxy/debug build/ADB
- `consumer`: blocks root/debugger/hooking/debug build, detects others
- `enterprise`: blocks root/emulator/debugger/hooking/proxy/VPN/debug build/ADB

This is equivalent to:
```dart
SecurityConfig(
  expectedSignatures: ['...'],
  allowRootedDevices: false,   // Block rooted devices
  allowEmulators: false,       // Block emulators
  allowDebugMode: false,       // Block debug builds
  blockOnHooking: true,        // Block Frida/Xposed
  blockOnDebugger: true,       // Block debugger
  blockOnProxy: true,          // Block proxy/MITM
  blockOnVpn: false,           // Allow VPN
  blockOnDeveloperOptions: false, // Optional: block developer options
  blockOnAdb: false,           // Optional: block USB debugging
)
```

#### Custom Configuration

Mix and match settings:

```dart
await FlutterMastgSecurity.configure(
  config: SecurityConfig(
    expectedSignatures: ['YOUR_SHA256'],
    allowRootedDevices: false,
    allowEmulators: true,      // Allow emulators for QA
    allowDebugMode: false,
    blockOnHooking: true,
    blockOnDebugger: true,
    blockOnProxy: true,
    blockOnVpn: false,
    blockOnDeveloperOptions: false,
    blockOnAdb: true,          // Example: block ADB in production
  ),
);
```

### SSL Pinning Bootstrap Helper

For startup initialization, you can build pin config with asset certificates
in one call:

```dart
final pinConfig = await CertificatePinConfig.fromAssetCertificates(
  pins: {
    'api.example.com': [
      'BASE64_SPKI_PIN_1',
      'BASE64_SPKI_PIN_2', // key rotation
    ],
  },
  certificateAssetPaths: {
    // Optional legacy fallback (full cert bytes)
    'api.example.com': 'assets/certificates/fullchain.pem',
  },
  allowOnFailure: false, // true only for local development
);

final pinned = PinnedHttpClient(config: pinConfig);
```

Or install globally for all `dart:io` HTTP clients (this also covers Dio's
default adapter):

```dart
HttpOverrides.global = PinnedHttpOverrides(config: pinConfig);
```

How pinning behaves:
- Pins are SPKI SHA-256 hashes (RFC 7469), checked on **every** TLS handshake
  to a pinned host, not only the first one.
- Ship at least two pins (current key and a backup) so you can rotate keys
  without locking users out. Publish the new pin in an app release **before**
  the server switches keys.
- Connections to pinned hosts through an HTTP proxy are refused.
- A certificate that fails normal OS validation is never accepted because its
  pin matches.
- Keep `allowOnFailure: false` in release builds.

Get the pin of a live server:

```bash
openssl s_client -servername api.example.com -connect api.example.com:443 </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout \
  | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | base64
```

For the backup pin, generate a spare key pair, keep the private key offline,
and pin its public key:

```bash
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out backup.key
openssl pkey -in backup.key -pubout -outform der | openssl dgst -sha256 -binary | base64
```

**Certificate renewal:** the pin is the server's *public key*, not the
certificate. The server team must renew certificates with the **same private
key** (certbot: `--reuse-key`; Let's Encrypt clients create a new key on each
renewal by default). Moving to a new key (for example the backup key) needs an
app release with that pin first, and time for users to update. Otherwise
every installed app refuses to connect.

### Configuration Options Reference

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `expectedSignatures` | `List<String>` | `[]` | SHA-256 fingerprints of valid app signatures |
| `allowRootedDevices` | `bool` | `false` | If `true`, rooted/jailbroken devices won't block |
| `allowEmulators` | `bool` | `false` | If `true`, emulators/simulators won't block |
| `allowDebugMode` | `bool` | `false` | If `true`, debug builds won't block |
| `blockOnHooking` | `bool` | `true` | If `true`, Frida/Xposed detection blocks |
| `blockOnDebugger` | `bool` | `true` | If `true`, debugger attachment blocks |
| `blockOnProxy` | `bool` | `true` | If `true`, HTTP proxy detection blocks |
| `blockOnVpn` | `bool` | `false` | If `true`, VPN connection blocks |
| `blockOnDeveloperOptions` | `bool` | `false` | If `true`, Android Developer Options enabled blocks |
| `blockOnAdb` | `bool` | `false` | If `true`, Android USB debugging (ADB) enabled blocks |
| `blockOnUntrustedAccessibilityService` | `bool` | `false` | If `true`, an enabled Android accessibility service that is neither preinstalled nor from a trusted store blocks (on in `banking` and `enterprise`) |

Available presets:
- `SecurityConfig.development()`
- `SecurityConfig.production(...)`
- `SecurityConfig.banking(...)`
- `SecurityConfig.consumer(...)`
- `SecurityConfig.enterprise(...)`

---

## Platform Setup

### Android Setup

#### 1. AndroidManifest.xml (Auto-included)

The plugin automatically adds required permissions. No manual changes needed.

#### 2. Play Integrity (planned)

Play Integrity attestation is not implemented yet: on Android,
`requestAttestation` throws `AttestationException` with code `UNSUPPORTED`
instead of returning a token. `configure(cloudProjectNumber: ...)` is accepted
so your setup code will not need to change when it lands.

#### 3. Get Your App Signature

For release builds:
```bash
keytool -list -v -keystore your-release.keystore | grep SHA256
```

For debug builds:
```bash
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android | grep SHA256
```

**Apps on Google Play:** with Play App Signing, Google re-signs your app, so
installs from Play carry Google's **app signing key**, not your upload key.
Copy its SHA-256 from Play Console → Test and release → App integrity → App
signing → *App signing key certificate*. Use SHA-256, not SHA-1. List the
upload key's SHA-256 too if you test release builds you signed yourself:

```dart
expectedSignatures: [
  'APP_SIGNING_KEY_SHA256', // installs from Play
  'UPLOAD_KEY_SHA256',      // your own release builds
],
```

`verifySignature` runs on the device, so a hooked app can fake it. Treat it as
an extra layer; the server-side check of the signing certificate in an
attestation verdict is the one to rely on.

Remove colons from the output and use in config:
```dart
SecurityConfig.production(
  expectedSignatures: ['A1B2C3D4E5F6...'], // SHA-256 without colons
)
```

#### 4. ProGuard / R8

The plugin ships its own consumer rules, so nothing is needed for release
builds with `minifyEnabled true`. If you maintain your own rules, keep:
```proguard
-keep class com.iamnabink.mastg_security.** { *; }
```

### iOS Setup

#### 1. Info.plist Configuration

Add to `ios/Runner/Info.plist` for proxy and jailbreak app detection:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
    <!-- Jailbreak detection -->
    <string>cydia</string>
    <string>sileo</string>
    <string>zbra</string>
    <string>filza</string>
    <!-- Proxy/MITM tool detection -->
    <string>charles</string>
    <string>proxyman</string>
    <string>httpcatcher</string>
    <string>surge</string>
    <string>quantumult</string>
    <string>shadowrocket</string>
    <string>potatso</string>
    <string>loon</string>
    <string>stash</string>
    <string>thor</string>
</array>
```

#### 2. App Attest Setup

1. In [Apple Developer Portal](https://developer.apple.com), enable App Attest for your App ID
2. In Xcode: **Signing & Capabilities** → **+ Capability** → **App Attest**

#### 3. Minimum iOS Version

iOS 14.0+ is required for App Attest. With CocoaPods, set it in `ios/Podfile`:
```ruby
platform :ios, '14.0'
```
With Swift Package Manager, set the iOS deployment target of the Runner
target to 14.0 or later.

---

## API Reference

### Core Methods

#### `FlutterMastgSecurity.configure()`

Initialize the plugin with your settings:

```dart
await FlutterMastgSecurity.configure(
  cloudProjectNumber: 123456789,  // Optional; reserved for Play Integrity
  config: SecurityConfig(...),     // Optional security configuration
);
```

#### `FlutterMastgSecurity.runSecurityCheck()`

Run a comprehensive security check:

```dart
final status = await FlutterMastgSecurity.runSecurityCheck();

print(status.isSecure);    // true if no blocking threats
print(status.shouldBlock); // true if any blocking threat detected
print(status.threats);     // List<SecurityThreat>
```

#### `FlutterMastgSecurity.quickSecurityCheck()`

Run the individual checks in parallel from Dart. Neither check calls
attestation:

```dart
final status = await FlutterMastgSecurity.quickSecurityCheck();
```

### Individual Checks

```dart
// Root/Jailbreak detection
final isRooted = await FlutterMastgSecurity.isRooted();

// Emulator/Simulator detection
final isEmulator = await FlutterMastgSecurity.isEmulator();

// Debugger detection
final isDebugger = await FlutterMastgSecurity.isDebuggerAttached();

// Hooking framework detection (Frida, Xposed, etc.)
final isHooked = await FlutterMastgSecurity.isHookingDetected();

// HTTP Proxy detection
final isProxy = await FlutterMastgSecurity.isProxyEnabled();

// VPN detection
final isVpn = await FlutterMastgSecurity.isVpnActive();

// Android only: Developer options
final isDevOptions = await FlutterMastgSecurity.isDeveloperOptionsEnabled();

// Android only: USB debugging (ADB)
final isAdbEnabled = await FlutterMastgSecurity.isAdbEnabled();

// Android only: enabled accessibility services from untrusted sources
final services = await FlutterMastgSecurity.getUntrustedAccessibilityServices();
```

### Attestation

```dart
try {
  // iOS: App Attest. The nonce must come from your server.
  final result = await FlutterMastgSecurity.requestAttestation(
    nonce: serverNonce,
  );
  await api.verifyAttestation(result.token); // verify server-side
} on AttestationException catch (e) {
  // e.code == 'UNSUPPORTED' on Android until Play Integrity lands.
  // Fail closed: do not allow the high-risk operation.
}
```

#### Attestation: who does what

An attestation token proves nothing until **your server** checks it. The
plugin only fetches it.

| Who | Does |
|-----|------|
| Plugin | Gets the token from App Attest (iOS) or Play Integrity (Android, planned) and maps failures to `AttestationException` codes |
| Your app | Asks the server for a nonce, sends the token with the sensitive request, and fails closed on any error |
| Your server | Issues single-use nonces, verifies the token with Apple or Google, checks the verdict (nonce, app id, signing certificate, device integrity) and allows or denies the request |

Flow: server nonce → `requestAttestation(nonce:)` → token sent with the
request → server verifies → allow or deny. Never decide on the device: a
rooted or hooked phone can fake any local result.

### Device Info

```dart
final info = await FlutterMastgSecurity.getDeviceSecurityInfo();

print(info.platform);           // 'android' or 'ios'
print(info.model);              // Device model
print(info.osVersion);          // OS version
print(info.appVersion);         // App version
print(info.isRooted);           // Root/jailbreak status
print(info.isEmulator);         // Emulator status
print(info.isDebuggerAttached); // Debugger status
print(info.isHookingDetected);  // Hooking status
print(info.isProxyEnabled);     // Proxy status
print(info.isVpnActive);        // VPN status
print(info.isDeveloperOptionsEnabled); // Android developer options status
print(info.isAdbEnabled);       // Android ADB status
print(info.signatureSha256);    // App signature (Android)
print(info.installSource);      // Install source (see below)
print(info.isOfficialInstall);  // true for Play Store, App Store, TestFlight
```

`installSource` values:
- Android: the installer package name, e.g. `com.android.vending` (Play
  Store), or `unknown`.
- iOS: `appstore`, `testflight`, `sideloaded` (Xcode, ad hoc, enterprise; no
  store receipt) or `simulator`.

Like every on-device signal this can be spoofed on a compromised device: use
it for diagnostics and risk scoring, not as proof.

### Signature Verification

```dart
final isValid = await FlutterMastgSecurity.verifySignature(
  expectedSignatures: ['YOUR_SHA256_SIGNATURE'],
);
```

On iOS, passing `expectedSignatures` throws `UNSUPPORTED` by design. Use
App Attest + server-side verification for signature/integrity policy decisions.

### String Obfuscation

`EncryptedString` XORs a literal with a key so it does not show up in a plain
`strings` dump. The key ships inside the app, so this is **obfuscation, not
encryption**: never use it for real secrets (API keys, credentials). Keep
secrets on your server.

---

## Screen Protection

App-wide:

```dart
await FlutterMastgSecurity.enableScreenProtection();
// later
await FlutterMastgSecurity.disableScreenProtection();
```

For one page only:

```dart
ScreenProtectionScope(
  child: const PinEntryPage(),
)
```

- **Android:** `FLAG_SECURE` blocks screenshots and recording and hides the
  app-switcher preview.
- **iOS:** iOS has no `FLAG_SECURE`. The plugin draws the app inside a secure
  text-field layer, which the system leaves out of screenshots, recordings and
  mirroring, so captures show a blank screen. This relies on UIKit behavior
  Apple does not document as an API; check it on each new iOS version.

To show your own warning, listen to capture changes:

```dart
FlutterMastgSecurity.screenCaptureChanges.listen((isCaptured) {
  // true while recording / mirroring / screen sharing
});
```

`screenCaptureChanges` uses `UIScreen.isCaptured` on iOS and
`addScreenRecordingCallback` on Android 15+ (always `false` on Android 14 and
lower, where `FLAG_SECURE` still blanks captures). While you listen on iOS,
the native black mask is not shown so your app can render its own warning.

---

## Overlay Protection

Protects against UI redressing (tapjacking, fake login/OTP overlays) and
accessibility misuse such as keylogging (OWASP MASVS-PLATFORM-3, CWE-1021).
Turn it on once at startup:

```dart
await FlutterMastgSecurity.enableOverlayProtection();
```

On Android it applies to the whole activity window, so every Flutter screen
is covered:

| Control | Android | Effect |
|---------|---------|--------|
| `setHideOverlayWindows(true)` | 12+ | Other apps' overlay windows are hidden while the app is visible |
| `filterTouchesWhenObscured` | all | Touches that pass through another app's window are dropped |
| `accessibilityDataSensitive` | 14+ | Accessibility services that are not accessibility tools can't read the screen, get text events or act on it |

TalkBack, Switch Access and Voice Access are accessibility tools and keep
working. The plugin declares `HIDE_OVERLAY_WINDOWS` (install-time, no prompt).

Limits:

- On Android 11 and lower, a screen-dimmer or blue-light app draws an overlay
  over the whole screen, so the app ignores taps while it is on.
- On Android 13 and lower, a malicious accessibility service can still read
  the screen. Detect it and warn or block sensitive actions:

```dart
final services = await FlutterMastgSecurity.getUntrustedAccessibilityServices();
if (services.isNotEmpty) {
  // Ask the user to turn them off, or block login/transfers.
}
```

A service counts as untrusted unless it is preinstalled or was installed from
a trusted store. Its own `isAccessibilityTool` claim is ignored, since
sideloaded malware can declare it. `runSecurityCheck()` reports it as
`UNTRUSTED_ACCESSIBILITY_SERVICE`; set `blockOnUntrustedAccessibilityService`
to make it blocking.

iOS: `enableOverlayProtection` is a no-op that returns `true` (apps can't draw
over other apps), and `getUntrustedAccessibilityServices` is always empty.

---

## Security Features

### Root/Jailbreak Detection

Detects rooted Android devices and jailbroken iOS devices through multiple layers:

**Android:**
- su binary locations
- Magisk, KernelSU detection
- Root management apps
- System partition checks
- Native checks

**iOS:**
- Cydia, Sileo, Zebra apps
- Jailbreak file paths
- Symbolic link checks
- Fork ability test
- Dynamic library inspection

### Emulator Detection

**Android:** Uses scoring-based detection to minimize false positives:
- Build properties (HARDWARE, PRODUCT, MODEL)
- QEMU detection
- Hardware files
- Native checks

**iOS:** Compile-time simulator detection.

### Debugger Detection

**Android:**
- `Debug.isDebuggerConnected()`
- JDWP thread detection
- TracerPid check
- Native ptrace detection

**iOS:**
- sysctl P_TRACED flag
- Exception ports check

### Hooking Detection

Detects runtime manipulation frameworks:

**Android:**
- Frida (ports 27042/27043, /proc/maps)
- Xposed Framework
- LSPosed
- Magisk Hide
- Substrate

**iOS:**
- Frida port check
- Suspicious dylibs (frida, cycript, ssl_kill)
- Substrate detection

### Proxy Detection

Detects HTTP proxies that could intercept traffic:

**Android:**
- System proxy settings
- WiFi proxy configuration
- Known proxy apps (Charles, Burp, etc.)
- MITM tools

**iOS:**
- CFNetwork proxy settings
- Known proxy apps via URL schemes (Charles, Proxyman, etc.)

### VPN Detection

**Android:**
- NetworkCapabilities TRANSPORT_VPN
- Network interface names (tun, tap, ppp)
- Route table analysis

**iOS:**
- Scoped network settings: a connected VPN (IKEv2, IPsec, WireGuard,
  OpenVPN or any NetworkExtension app) shows up as a `utun`/`ipsec`/`ppp`/`tap`
  scope
- `ipsec` interfaces holding a routable address
- iOS's own `utun` interfaces (iCloud Private Relay, system services) and the
  carrier `ipsec` tunnel used by Wi-Fi calling and VoLTE are not reported as a
  VPN

---

## Examples

### Complete Example

```dart
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_mastg_security/flutter_mastg_security.dart';

class AppSecurityConfig {
  static const List<String> expectedSignatures = [
    'A1B2C3D4E5F6...',
  ];
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await FlutterMastgSecurity.configure(
    config: kDebugMode
        ? SecurityConfig.development()
        : SecurityConfig.production(
            expectedSignatures: AppSecurityConfig.expectedSignatures,
            blockOnProxy: true,
            blockOnVpn: false,
          ),
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: SecurityGate(
        onSecurityCheckFailed: (status) {
          debugPrint('Security threats: ${status.threats}');
        },
        onSecurityCheckPassed: (status) {
          debugPrint('Security check passed');
        },
        child: const HomePage(),
      ),
    );
  }
}
```

### Custom Security Screen

```dart
SecurityGate(
  blockedWidget: (status) => Scaffold(
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.security, size: 64, color: Colors.red),
          // Keep the message generic in production: listing the exact
          // threats tells an attacker which check to bypass.
          const Text('This device does not meet our security requirements.'),
        ],
      ),
    ),
  ),
  child: const HomePage(),
)
```

### Server-Side Attestation Flow

```dart
Future<void> secureApiCall() async {
  // 1. Get nonce from your server
  final nonce = await api.getNonce();

  // 2. Request attestation
  final attestation = await FlutterMastgSecurity.requestAttestation(nonce: nonce);

  // 3. Send token to your server for verification (never trust it locally)
  final response = await api.verifyAndGetData(
    attestationToken: attestation.token,
  );

  // 4. Use verified data
  processData(response);
}
```

---

## Threat Codes

| Code | Severity | Description |
|------|----------|-------------|
| `ROOT_DETECTED` / `JAILBREAK_DETECTED` | High | Device is rooted/jailbroken |
| `EMULATOR_DETECTED` / `SIMULATOR_DETECTED` | Medium | Running on emulator |
| `DEBUGGER_DETECTED` | Critical | Debugger is attached |
| `HOOKING_DETECTED` | Critical | Frida/Xposed detected |
| `PROXY_DETECTED` | High | HTTP proxy configured |
| `VPN_DETECTED` | Medium | VPN is active |
| `DEVELOPER_OPTIONS_ENABLED` | Medium | Android Developer Options enabled |
| `ADB_ENABLED` | High | Android USB debugging enabled |
| `UNTRUSTED_ACCESSIBILITY_SERVICE` | High | Android accessibility service from an untrusted source is enabled |
| `DEBUG_BUILD` | Low | App is debug build |
| `SIGNATURE_MISMATCH` | Critical | App signature mismatch |

---

## Contributing

Issues and pull requests are welcome on
[GitHub](https://github.com/iamnabink/flutter_security): fork the repo,
branch from `main`, and include tests (`flutter test`) with your change.
Changes to native code need a check on a real device. Play Integrity support
for Android is the most wanted contribution. Security
issues: please report them privately through the contact on
[nabrajkhadka.com.np](https://nabrajkhadka.com.np) instead of a public issue.

## License

MIT © [Nabraj Khadka](https://nabrajkhadka.com.np). See [LICENSE](LICENSE).
