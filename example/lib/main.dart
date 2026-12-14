import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_mastg_security/flutter_mastg_security.dart';

// =============================================================================
// MAIN ENTRY POINT
// =============================================================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure Flutter MASTG Security
  // Development: permissive settings for testing
  // Production: strict security (blocks rooted, emulator, debugger, hooking, proxy)
  await FlutterMastgSecurity.configure(
    config: kDebugMode
        ? SecurityConfig.development() // Permissive for testing
        : SecurityConfig.production(
            // Your release signing certificate SHA-256 fingerprint(s).
            expectedSignatures: const [],
            blockOnProxy: true, // Block proxy/MITM tools
            blockOnVpn: false, // Allow VPN (optional)
          ),
  );

  runApp(const MyApp());
}

// =============================================================================
// APP WITH SECURITY GATE
// =============================================================================

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter MASTG Security Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: SecurityGate(
        onSecurityCheckFailed: (status) {
          debugPrint('Security threats detected: ${status.threats}');
        },
        onSecurityCheckPassed: (status) {
          debugPrint('Security check passed');
        },
        loadingWidget: const _LoadingScreen(),
        child: const HomePage(),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Verifying security...'),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// HOME PAGE - SECURITY DASHBOARD
// =============================================================================

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  SecurityStatus? _status;
  DeviceSecurityInfo? _deviceInfo;
  bool _isLoading = false;
  bool _screenProtected = false;
  bool _overlayProtected = false;

  @override
  void initState() {
    super.initState();
    _runSecurityCheck();
  }

  Future<void> _runSecurityCheck() async {
    setState(() => _isLoading = true);
    try {
      final status = await FlutterMastgSecurity.runSecurityCheck();
      final info = await FlutterMastgSecurity.getDeviceSecurityInfo();
      setState(() {
        _status = status;
        _deviceInfo = info;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter MASTG Security'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _runSecurityCheck,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _runSecurityCheck,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildStatusCard(),
                  const SizedBox(height: 16),
                  _buildSecurityChecksCard(),
                  const SizedBox(height: 16),
                  _buildDeviceInfoCard(),
                  const SizedBox(height: 16),
                  _buildActionsCard(),
                ],
              ),
            ),
    );
  }

  /// Raw signals shown in the checklist (independent of [SecurityConfig] blocking).
  bool get _dashboardShowsAnyDetection {
    final d = _deviceInfo;
    if (d == null) return false;
    return d.isRooted ||
        d.isEmulator ||
        d.isDebuggerAttached ||
        d.isHookingDetected ||
        d.isDebuggable ||
        d.isProxyEnabled ||
        d.isVpnActive ||
        d.isDeveloperOptionsEnabled ||
        d.isAdbEnabled ||
        d.isUntrustedAccessibilityServiceEnabled;
  }

  Widget _buildStatusCard() {
    final gateOpen = _status?.isSecure ?? false;
    final anyDetection = _dashboardShowsAnyDetection;
    // In development config, blocking flags are off but the checklist still shows
    // emulator/debugger/debug build — avoid implying "no issues" when rows are orange.
    final needsAttention = gateOpen && anyDetection;

    final Color cardTint;
    final Color iconColor;
    final IconData icon;
    final String title;
    final String subtitle;

    if (!gateOpen) {
      cardTint = Colors.red[50]!;
      iconColor = Colors.red;
      icon = Icons.gpp_bad;
      title = 'THREATS DETECTED';
      subtitle =
          '${_status?.threats.where((t) => t.isBlocking).length ?? _status?.threats.length ?? 0} blocking issue(s)';
    } else if (needsAttention) {
      cardTint = Colors.orange[50]!;
      iconColor = Colors.orange[800]!;
      icon = Icons.info_outline;
      title = 'ATTENTION';
      subtitle = kDebugMode
          ? 'Non-blocking detections (development config). Use a release build for strict gating.'
          : 'Security signals detected; review the checklist below.';
    } else {
      cardTint = Colors.green[50]!;
      iconColor = Colors.green;
      icon = Icons.verified_user;
      title = 'SECURE';
      subtitle = 'No security issues found';
    }

    return Card(
      color: cardTint,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: iconColor,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: gateOpen && !needsAttention
                          ? Colors.green[600]
                          : !gateOpen
                              ? Colors.red[600]
                              : Colors.orange[900],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityChecksCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.security, color: Colors.indigo),
                SizedBox(width: 8),
                Text(
                  'Security Checks',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(),
            _buildCheckItem('Root/Jailbreak', _deviceInfo?.isRooted ?? false),
            _buildCheckItem('Emulator', _deviceInfo?.isEmulator ?? false),
            _buildCheckItem(
                'Debugger', _deviceInfo?.isDebuggerAttached ?? false),
            _buildCheckItem('Hooking', _deviceInfo?.isHookingDetected ?? false),
            _buildCheckItem('Debug Build', _deviceInfo?.isDebuggable ?? false),
            _buildCheckItem(
                'Proxy Enabled', _deviceInfo?.isProxyEnabled ?? false),
            _buildCheckItem('VPN Active', _deviceInfo?.isVpnActive ?? false),
            _buildCheckItem('Developer Options',
                _deviceInfo?.isDeveloperOptionsEnabled ?? false),
            _buildCheckItem(
                'USB Debugging (ADB)', _deviceInfo?.isAdbEnabled ?? false),
            _buildCheckItem('Untrusted Accessibility',
                _deviceInfo?.isUntrustedAccessibilityServiceEnabled ?? false),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckItem(String label, bool detected) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            detected ? Icons.warning_amber : Icons.check_circle,
            color: detected ? Colors.orange : Colors.green,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: detected ? Colors.orange[100] : Colors.green[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              detected ? 'DETECTED' : 'OK',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: detected ? Colors.orange[800] : Colors.green[800],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceInfoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.phone_android, color: Colors.indigo),
                SizedBox(width: 8),
                Text(
                  'Device Info',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(),
            _buildInfoRow('Platform', _deviceInfo?.platform ?? '-'),
            // A hardware identifier, not the marketing name: iPhone13,3 is an
            // iPhone 12 Pro.
            _buildInfoRow('Model (hardware ID)', _deviceInfo?.model ?? '-'),
            _buildInfoRow('OS Version', _deviceInfo?.osVersion ?? '-'),
            _buildInfoRow('App Version', _deviceInfo?.appVersion ?? '-'),
            _buildInfoRow('Install Source', _deviceInfo?.installSource ?? '-'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.touch_app, color: Colors.indigo),
                SizedBox(width: 8),
                Text(
                  'Actions',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            _buildActionButton(
              'Quick Security Check',
              Icons.flash_on,
              Colors.blue,
              _quickCheck,
            ),
            const SizedBox(height: 8),
            _buildActionButton(
              'Request Attestation',
              Icons.verified_user,
              Colors.teal,
              _requestAttestation,
            ),
            SwitchListTile(
              key: const Key('screenProtectionSwitch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Screen protection'),
              subtitle: const Text('Blank screenshots and recordings'),
              value: _screenProtected,
              onChanged: _setScreenProtection,
            ),
            SwitchListTile(
              key: const Key('overlayProtectionSwitch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Overlay protection'),
              subtitle: const Text(
                'Hide overlays, drop obscured taps, restrict accessibility',
              ),
              value: _overlayProtected,
              onChanged: _setOverlayProtection,
            ),
            _buildActionButton(
              'Untrusted Accessibility Services',
              Icons.accessibility_new,
              Colors.deepOrange,
              _showUntrustedAccessibilityServices,
            ),
            const SizedBox(height: 8),
            // Type here while an accessibility logger runs to check what it sees.
            const TextField(
              key: Key('sensitiveField'),
              decoration: InputDecoration(labelText: 'Test sensitive field'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Future<void> _quickCheck() async {
    setState(() => _isLoading = true);
    try {
      final status = await FlutterMastgSecurity.quickSecurityCheck();
      if (!mounted) return;
      _showResultDialog(
        status.isSecure ? 'Secure' : 'Issues Found',
        status.isSecure
            ? 'Quick check passed!'
            : 'Threats: ${status.threats.map((t) => t.code).join(', ')}',
        status.isSecure,
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _requestAttestation() async {
    // Demo only: a real app gets a single-use nonce from its server and
    // verifies the token there. Play Integrity needs URL-safe base64.
    final random = Random.secure();
    final nonce = base64UrlEncode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    try {
      final result =
          await FlutterMastgSecurity.requestAttestation(nonce: nonce);
      if (!mounted) return;
      _showResultDialog(
        'Attestation token',
        'Platform: ${result.platform}\n'
            'Token length: ${result.token.length}\n'
            'Verify it on your server.',
        true,
      );
    } on AttestationException catch (e) {
      if (!mounted) return;
      _showResultDialog('Attestation failed', '${e.code}: ${e.message}', false);
    }
  }

  Future<void> _setScreenProtection(bool enabled) async {
    final ok = enabled
        ? await FlutterMastgSecurity.enableScreenProtection()
        : await FlutterMastgSecurity.disableScreenProtection();
    if (!mounted) return;
    setState(() => _screenProtected = ok ? enabled : _screenProtected);
  }

  Future<void> _setOverlayProtection(bool enabled) async {
    final ok = enabled
        ? await FlutterMastgSecurity.enableOverlayProtection()
        : await FlutterMastgSecurity.disableOverlayProtection();
    if (!mounted) return;
    setState(() => _overlayProtected = ok ? enabled : _overlayProtected);
  }

  Future<void> _showUntrustedAccessibilityServices() async {
    final packages =
        await FlutterMastgSecurity.getUntrustedAccessibilityServices();
    if (!mounted) return;
    _showResultDialog(
      packages.isEmpty ? 'None found' : 'Untrusted services',
      packages.isEmpty
          ? 'No untrusted accessibility service is enabled.'
          : packages.join('\n'),
      packages.isEmpty,
    );
  }

  void _showResultDialog(String title, String message, bool success) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              success ? Icons.check_circle : Icons.error,
              color: success ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
