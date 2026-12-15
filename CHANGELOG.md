# Changelog

## 1.3.1

* **SSL pinning fails closed** on configuration mistakes that used to leave a
  host unpinned without any error:
  * a host listed with an empty pin list is refused;
  * a host whose certificate asset can't be loaded
    (`CertificatePinConfig.fromAssetCertificates`) is refused;
  * host names in `pins` and `legacyCertificates` are no longer
    case-sensitive.
  * **Behavior change:** to leave a host unpinned, remove it from the config.
    `allowOnFailure: true` (dev only) still connects.
* **`ScreenProtectionScope` no longer drops protection that is still needed:**
  closing a protected page keeps app-wide protection on, and replacing one
  protected page with another (`pushReplacement`) keeps the new page protected.
* Android: `verifySignature` no longer writes the check name and the expected
  and actual certificate fingerprints to logcat.
* Android: the native checks log nothing in release builds. They used to write
  what they found (emulator file, `su` path, Frida port, VPN interface) to
  logcat.
* README: the Attestation Integration Guide now links straight to the Google
  Cloud, Play Console and Apple Developer pages for enabling the APIs and
  getting the project number, service account and root certificate. It also
  lists what to give your backend team, what they need to build for Google and
  Apple with links to the official guides, a setup checklist, and a known
  limitation of the saved App Attest key.
* README: new **Known Limitations and Recommendations** section: current
  behaviors to plan for, by severity, with what your app should do. No code
  changed for these.

## 1.3.0

* **Play Integrity attestation (Android):** `requestAttestation(nonce:)` now
  returns a Play Integrity token (classic request) instead of throwing
  `UNSUPPORTED`. Uses `com.google.android.play:integrity` 1.4.0, the newest
  release that keeps `minSdk` 21. `configure(cloudProjectNumber:)` is passed
  to the request when set.
  * Play Integrity errors map to `AttestationException` codes:
    `INVALID_ARGUMENT` (nonce or Cloud project number), `SERVICE_UNAVAILABLE`
    (no or outdated Google Play), `TRANSIENT_ERROR` (network, quota, Google
    servers; new code) and `ATTESTATION_FAILED`.
  * The token is not decoded on the device: your server must verify it with
    Google.
  * **Behavior change:** on Android, `requestAttestation` no longer always
    throws `UNSUPPORTED`; it returns a token on devices with Google Play.
    Make sure your server verifies that token before you rely on it.
* README:
  * New **Attestation Integration Guide**, an eight-step guide from Play
    Console and App Attest setup to server verification and testing, linked
    from the feature table, with an error-code table.
  * New **How It Works** section: a chart of the Dart, Android, iOS and server
    layers, and the flow of a security check.
  * Play App Signing: use the app signing key's SHA-256 from Play Console,
    not the upload key or SHA-1.
  * SSL pinning: an `openssl` command to get a host's SPKI pin, and why the
    server must renew its certificate with the same key (or ship the new pin
    first).
  * The iOS device model is a hardware identifier (for example, `iPhone13,3` is an iPhone 12 Pro).
* Example app: the demo nonce is now random URL-safe base64.

## 1.2.0

* **Overlay protection (Android)** against UI redressing and accessibility
  misuse (OWASP MASVS-PLATFORM-3, CWE-1021):
  * `FlutterMastgSecurity.enableOverlayProtection()` /
    `disableOverlayProtection()`: hides other apps' overlays (Android 12+,
    `setHideOverlayWindows`), drops touches that pass through another app's
    window (`filterTouchesWhenObscured`), and keeps accessibility services
    that are not accessibility tools from reading or acting on the app
    (Android 14+, `accessibilityDataSensitive`). Reapplied when the activity
    is recreated. No-op on iOS.
  * The plugin manifest declares `HIDE_OVERLAY_WINDOWS` (install-time).
* **Untrusted accessibility service detection (Android):**
  * `FlutterMastgSecurity.getUntrustedAccessibilityServices()` lists enabled
    services that are neither preinstalled nor installed from a trusted store.
  * New threat code `UNTRUSTED_ACCESSIBILITY_SERVICE` in `runSecurityCheck()`
    and `quickSecurityCheck()`, and
    `DeviceSecurityInfo.isUntrustedAccessibilityServiceEnabled`.
  * New `SecurityConfig.blockOnUntrustedAccessibilityService` (default
    `false`). **Behavior change:** it is `true` in the `banking` and
    `enterprise` presets.
  * The plugin manifest queries apps that declare an accessibility service, so
    their installer can be checked on Android 11+.
* Example app: overlay protection switch, untrusted accessibility services
  check and a test text field.

## 1.1.0

First release on pub.dev.

* **Breaking (Android):** `requestAttestation` now throws
  `AttestationException` with code `UNSUPPORTED` instead of returning a
  placeholder token. Play Integrity is not wired yet; failing closed stops a
  server from mistaking the placeholder for a real verdict. The unused Play
  Integrity dependency was removed.
* iOS: Swift Package Manager support (CocoaPods still supported). Sources moved
  to `ios/flutter_mastg_security/Sources/flutter_mastg_security/`; the unused
  bridging header was removed.
* Android: ships `consumer-rules.pro`, so apps no longer need to add keep rules
  by hand.
* **Fix (iOS):** `installSource` reported `appstore` for Xcode, ad hoc,
  enterprise and simulator builds (so `isOfficialInstall` was `true`). It now
  needs a receipt file on disk, and simulator builds report `simulator`.
* **Fix (iOS):** `isVpnActive` was `true` on iPhones with Wi-Fi calling or
  VoLTE, whose carrier IMS traffic runs over an `ipsec` tunnel on the cellular
  address. That tunnel is no longer treated as a VPN.
* SSL pinning: pins are checked on every TLS handshake to a pinned host
  (via `HttpClient.connectionFactory`), hashing the full SPKI.
* SSL pinning: proxied connections to pinned hosts are refused, and an invalid
  certificate is never accepted because of a pin match.
* Android: package visibility `<queries>` added to the plugin manifest.
* No console logging in release builds.
* Tests for SSL pinning, connection handling, package visibility and screen
  capture changes.

## 1.0.4

* Added screenshot and screen-recording protection APIs:
  * `FlutterMastgSecurity.enableScreenProtection()`
  * `FlutterMastgSecurity.disableScreenProtection()`
  * `ScreenProtectionScope` widget for page-level protection.
* Added Android developer-mode signals:
  * `isDeveloperOptionsEnabled`
  * `isAdbEnabled`
  * New threat codes: `DEVELOPER_OPTIONS_ENABLED`, `ADB_ENABLED`.
* Added configurable blocking controls:
  * `blockOnDeveloperOptions`
  * `blockOnAdb`.
* Added policy presets for easier production hardening:
  * `SecurityConfig.banking(...)`
  * `SecurityConfig.consumer(...)`
  * `SecurityConfig.enterprise(...)`.
* Improved Android emulator/debugger reliability and reduced real-device false positives.
* Improved iOS VPN detection behavior to reduce false positives on real devices.
* Normalized cross-platform threat code handling and improved full-check consistency.
* Updated iOS signature behavior:
  * `verifySignature` now returns explicit `UNSUPPORTED` when expected signatures are provided, enforcing App Attest + server-side verification flow.
* Extended SSL pinning capabilities:
  * Added `PinnedHttpOverrides` for global `HttpOverrides` integration.
  * Added `CertificatePinConfig.fromAssetCertificates(...)` convenience helper.
  * Added compatibility fallbacks (SPKI primary, cert-hash fallback, legacy cert-bytes fallback).
* Updated README and example app for new APIs and improved status UX.

## 1.0.3
* Android package issue

## 1.0.2 - 2026-01-18

* Improved emulator detection to correctly support third-party emulators (e.g., BlueStacks).
* SSL certificate pinning fixed to use RFC 7469–compliant SPKI public key hashing (existing pins must be regenerated).

### ⚠️ Migration Required
**SSL Pinning:** All certificate pins must be regenerated using:
```bash
openssl s_client -connect api.example.com:443 -servername api.example.com </dev/null 2>/dev/null | \
  openssl x509 -pubkey -noout | \
  openssl pkey -pubin -outform der | \
  openssl dgst -sha256 -binary | \
  openssl enc -base64
```

**iOS VPN Detection:** No migration needed - automatic security improvement

### 🎯 Compliance
- SSL Pinning now compliant with RFC 7469 (Public Key Pinning)
- iOS VPN detection follows OWASP Mobile Security Guidelines
- No sensitive information logging in production builds

## 1.0.1

* Fixed false positive VPN detection on Xiaomi/Redmi and Vivo devices
  - Removed rmnet_data and ccmni from VPN interface detection (standard mobile data interfaces)
* Fixed false positive root detection on MIUI and FunTouch OS devices
  - Removed /data/adb/modules from Magisk check (can exist without root)
  - Fixed checkRWSystem() to use precise mount line parsing

## 1.0.0

* Initial release
* Play Integrity API support (Android)
* App Attest support (iOS)
* Root/Jailbreak detection
* Emulator/Simulator detection
* Anti-debugging protection
* Hooking framework detection (Frida, Xposed, Substrate)
* App signature verification
* SSL Certificate Pinning
* String encryption utilities
* SecurityGate widget
* Native C security layer (Android)
