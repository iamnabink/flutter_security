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
| **Attestation** | Play Integrity (Android), App Attest (iOS). **Not automatic:** needs your server, see the [Attestation Integration Guide](#attestation-integration-guide) | ✅ | ✅ |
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

✅ for attestation means the plugin **fetches the token**. The token protects
nothing until your server verifies it: follow the
[Attestation Integration Guide](#attestation-integration-guide).

## Table of Contents

- [How It Works](#how-it-works)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Configuration](#configuration)
- [Platform Setup](#platform-setup)
- [Attestation Integration Guide](#attestation-integration-guide)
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
│  Play Integrity               │ │                             │
│        │ JNI                  │ │                             │
│  C layer: root, emulator,     │ │                             │
│  debugger, hooking, proxy,    │ │                             │
│  VPN                          │ │                             │
└──────────────┬────────────────┘ └──────────────┬──────────────┘
               └────────────────┬────────────────┘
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
  flutter_mastg_security: ^1.3.0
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

#### 2. Play Integrity

Needed only for attestation: see step 1 of the [Attestation Integration Guide](#attestation-integration-guide).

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

Needed only for attestation: see step 2 of the [Attestation Integration Guide](#attestation-integration-guide).

#### 3. Minimum iOS Version

iOS 14.0+ is required for App Attest. With CocoaPods, set it in `ios/Podfile`:
```ruby
platform :ios, '14.0'
```
With Swift Package Manager, set the iOS deployment target of the Runner
target to 14.0 or later.

---

## Attestation Integration Guide

Attestation is **not automatic**. `requestAttestation` only returns a token
from Google or Apple. The token protects nothing until your server checks it
and refuses requests that fail. You need all eight steps below; the plugin
covers only the token itself.

| Step | Who | What |
|------|-----|------|
| 1 | You, once | Play Console: link a Google Cloud project |
| 2 | You, once | Xcode / Apple Developer: App Attest capability and entitlement |
| 3 | Server | Endpoint that issues single-use nonces |
| 4 | App | Get a nonce, call `requestAttestation`, send the token with the sensitive request |
| 5 | Server | Verify Android tokens with Google |
| 6 | Server | Verify iOS attestations and assertions |
| 7 | Server | Allow or deny, and decide which actions need attestation |
| 8 | You | Test it, including the failures |

Never decide on the device: a rooted or hooked phone can fake any local
result, and the server is the only place a check can't be skipped.

### 1. Android: Play Console setup

1. Play Console → Test and release → App integrity → **Play Integrity API**:
   link a Google Cloud project, and enable the Play Integrity API in it.
2. In that Cloud project, create a service account for your server.
3. Pass `cloudProjectNumber` to `configure()` if the app is not distributed
   through Google Play or its Cloud project is not linked in Play Console.
   Otherwise it is optional.
4. Note the **app signing key** SHA-256 (Play Console → App integrity → App
   signing). Your server compares it in step 5. It is not your upload key.

The plugin uses a *classic* request (`com.google.android.play:integrity`
1.4.0, added for you). Classic requests have a daily quota, 10,000 per app by
default; you can ask Google for more.

### 2. iOS: App Attest setup

1. In the [Apple Developer Portal](https://developer.apple.com), enable App
   Attest for your App ID.
2. In Xcode: **Signing & Capabilities** → **+ Capability** → **App Attest**.
3. Set `com.apple.developer.devicecheck.appattest-environment` to
   `production` in the release entitlements. The default, `development`,
   gives tokens your production server must reject.
4. Note your **Team ID** and **bundle ID**: the server checks them in step 6.

App Attest needs iOS 14+ and a real device; the simulator always fails with
`SERVICE_UNAVAILABLE`.

### 3. Server: issue a nonce

Add an endpoint such as `POST /attestation/nonce` that returns
`{ "nonce": "..." }`:

- Generate at least 16 random bytes (32 is a good size) with a secure random
  generator and encode them as **URL-safe base64**. Play Integrity rejects
  anything else, and one format keeps both platforms the same.
- Store it against the user's session, mark it single-use, and let it expire
  within a few minutes.
- For a high-risk action, tie the nonce to that action (for example, the
  transfer being confirmed) so its token can't be used for a different one.

### 4. App: request the token and send it

```dart
Future<Map<String, Object?>> attest(String nonce) async {
  for (var attempt = 1; ; attempt++) {
    try {
      final att = await FlutterMastgSecurity.requestAttestation(nonce: nonce);
      return {
        'platform': att.platform,
        'token': att.token,
        if (att.keyId != null) 'keyId': att.keyId, // iOS
        if (att.platform == 'ios')
          'isAttestation': att.metadata['isAttestation'], // false = assertion
      };
    } on AttestationException catch (e) {
      if (e.code != 'TRANSIENT_ERROR' || attempt == 3) rethrow;
      await Future<void>.delayed(Duration(seconds: attempt * 2));
    }
  }
}

// Before a sensitive request:
final nonce = await api.getAttestationNonce();
final attestation = await attest(nonce);
await api.confirmTransfer(transferId: id, attestation: attestation);
```

Handle failures by code. Never treat a failure as a pass:

| Code | Meaning | What to do |
|------|---------|------------|
| `INVALID_ARGUMENT` | Bad nonce format, or a missing or wrong Cloud project number (Play error -16: the app isn't on Play and `cloudProjectNumber` isn't set) | Bug: fix it, don't retry |
| `SERVICE_UNAVAILABLE` | No or outdated Google Play (for example, Huawei); iOS below 14 or no App Attest (simulator) | Tell the server, and let its policy decide (step 7) |
| `TRANSIENT_ERROR` | Network, quota or Google server problem (Android) | Retry a few times with backoff (as above), then fail |
| `ATTESTATION_FAILED`, `ASSERTION_FAILED`, `KEY_GENERATION_FAILED`, `HASH_FAILED` | The platform refused | Fail closed |

Ask for attestation before sensitive actions (login on a new device, device
binding, transfers, adding a payee, changing a PIN), not on every API call.

### 5. Server: verify an Android token

Only Google can decrypt the token. Call the Play Integrity API with the
service account from step 1 (OAuth scope
`https://www.googleapis.com/auth/playintegrity`, or Google's client library):

```http
POST https://playintegrity.googleapis.com/v1/{packageName}:decodeIntegrityToken
Authorization: Bearer <service account access token>
Content-Type: application/json

{ "integrityToken": "<token from the app>" }
```

Then check `tokenPayloadExternal`:

- `requestDetails.nonce` is the nonce you issued, still unused (mark it used
  now), and `requestDetails.timestampMillis` is recent.
- `requestDetails.requestPackageName` is your package name.
- `appIntegrity.appRecognitionVerdict` is `PLAY_RECOGNIZED`.
- `appIntegrity.certificateSha256Digest` contains your app signing key from
  step 1 (base64url-encoded SHA-256).
- `deviceIntegrity.deviceRecognitionVerdict` contains
  `MEETS_DEVICE_INTEGRITY` (or `MEETS_STRONG_INTEGRITY` for your riskiest
  actions).
- Optional: `accountDetails.appLicensingVerdict` is `LICENSED`.

### 6. Server: verify an iOS token

iOS sends two kinds of token, told apart by `isAttestation`. In both, the
plugin's *client data hash* is the SHA-256 of the nonce string (UTF-8). Follow
Apple's *Validating apps that connect to your server*, or use a maintained
library that does.

**Attestation** (first call on an install, `isAttestation: true`). Decode the
CBOR object, then check:

- The certificate chain (`x5c`) ends at Apple's App Attestation root CA.
- SHA-256(`authData` + client data hash) equals the value in the leaf
  certificate's extension `1.2.840.113635.100.8.2`.
- SHA-256 of the leaf certificate's public key equals `keyId`, and so does
  the credential id in `authData`.
- `rpIdHash` is SHA-256 of `TEAMID.bundle.id` (step 2).
- The counter is 0, and the environment (`aaguid`) is `appattest`, not
  `appattestdevelop`, in production.
- The nonce is the one you issued and is still unused (mark it used).

Then store the public key and a counter of 0 for that `keyId`.

**Assertion** (every later call, `isAttestation: false`):

- Look up the public key stored for `keyId`. Unknown key: reject.
- Check the signature over SHA-256(`authenticatorData` + client data hash)
  with that key.
- `rpIdHash` matches, and the counter is higher than the stored one; save
  the new counter.
- The nonce is the one you issued and is still unused.

The key belongs to the app install, not the user: a reinstall or a new phone
sends a fresh attestation, so accept new keys for an existing user (and treat
it like a new device if that matters to you).

### 7. Server: decide

- Allow the request only when every check passes; otherwise refuse it.
- Return a plain error to the app, never the verdict details, and keep the
  details in your server logs.
- Decide which endpoints require attestation, and what to do with devices
  that can't attest (`SERVICE_UNAVAILABLE`): block them, or allow them with a
  stronger step such as OTP and lower limits. Never let them through silently.
- Keep enforcing limits and authorization on the server as before:
  attestation is one more signal, not a replacement.

### 8. Test it

- **Android:** install from a Play internal testing track. A sideloaded or
  debug build still gets a token if the app is on Play or `cloudProjectNumber`
  is set, but its verdict is not `PLAY_RECOGNIZED`, so your server should
  refuse it. An app that is on neither fails with `INVALID_ARGUMENT` (Play
  error -16).
- **iOS:** use a real device. Debug builds use the `development`
  environment, which your production server should refuse.
- **Failures to test on the server:** a reused nonce, an expired nonce, a
  token from another app or package, a sideloaded build, a rooted or
  jailbroken device, an iOS assertion with an old counter, and a missing
  token. Each must be refused.

---

## API Reference

### Core Methods

#### `FlutterMastgSecurity.configure()`

Initialize the plugin with your settings:

```dart
await FlutterMastgSecurity.configure(
  cloudProjectNumber: 123456789,  // Optional; Google Cloud project for Play Integrity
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
  // Android: Play Integrity. iOS: App Attest. The nonce comes from your server.
  final result = await FlutterMastgSecurity.requestAttestation(
    nonce: serverNonce,
  );
  await api.verifyAttestation(result.token); // verify server-side
} on AttestationException catch (e) {
  // Fail closed: do not allow the high-risk operation.
  // Error codes: step 4 of the Attestation Integration Guide.
}
```

`AttestationResult` holds `token`, `platform` (`android` or `ios`), `keyId`
(iOS only) and `metadata` (`isAttestation` on iOS). Calling this alone protects
nothing: follow the [Attestation Integration Guide](#attestation-integration-guide).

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

Works on Android (Play Integrity) and iOS (App Attest). The full setup and
the server's checks are in the [Attestation Integration Guide](#attestation-integration-guide).

```dart
Future<void> secureApiCall() async {
  // 1. Get a single-use nonce from your server
  final nonce = await api.getNonce();

  // 2. Request attestation
  final attestation = await FlutterMastgSecurity.requestAttestation(nonce: nonce);

  // 3. Send the token to your server, which verifies it (never trust it locally)
  final response = await api.verifyAndGetData(
    platform: attestation.platform,
    attestationToken: attestation.token,
    keyId: attestation.keyId, // iOS only
  );

  // 4. Use the data the server returned after verifying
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
Changes to native code need a check on a real device. Wanted: Play
Integrity *standard* requests (lower latency) and Google's remediation
dialogs. Security issues: please report them privately through the contact on
[nabrajkhadka.com.np](https://nabrajkhadka.com.np) instead of a public issue.

## License

MIT © [Nabraj Khadka](https://nabrajkhadka.com.np). See [LICENSE](LICENSE).
