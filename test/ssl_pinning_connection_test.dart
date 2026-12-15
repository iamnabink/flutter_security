import 'dart:io';

import 'package:flutter_mastg_security/src/protection/ssl_pinning.dart';
import 'package:flutter_test/flutter_test.dart';

/// End-to-end pinning tests against a local HTTPS server.
///
/// The client trusts the server's throwaway certificate, so normal TLS
/// validation passes. That is the case the old `badCertificateCallback`-only
/// pinning never checked.
void main() {
  late Directory tempDir;
  late String caPath;
  late String certPath;
  late String keyPath;
  late HttpServer server;
  late String serverPin;
  String? skipReason;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('pinning_test');
    final dir = tempDir.path;
    caPath = '$dir/ca.pem';
    certPath = '$dir/cert.pem';
    keyPath = '$dir/key.pem';
    File('$dir/leaf.ext').writeAsStringSync(
      'subjectAltName=DNS:localhost\nextendedKeyUsage=serverAuth\n',
    );
    // Generated at runtime: private keys must not be committed. A CA-signed
    // leaf is needed because Apple's trust evaluation rejects a bare
    // self-signed server certificate as an anchor.
    const ec = ['-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1'];
    final steps = [
      [
        'req',
        '-x509',
        ...ec,
        '-nodes',
        '-keyout',
        '$dir/ca.key',
        '-out',
        caPath,
        '-days',
        '1',
        '-subj',
        '/CN=Pinning Test CA',
        '-addext',
        'basicConstraints=critical,CA:TRUE',
        '-addext',
        'keyUsage=critical,keyCertSign'
      ],
      [
        'req',
        ...ec,
        '-nodes',
        '-keyout',
        keyPath,
        '-out',
        '$dir/leaf.csr',
        '-subj',
        '/CN=localhost'
      ],
      [
        'x509',
        '-req',
        '-in',
        '$dir/leaf.csr',
        '-CA',
        caPath,
        '-CAkey',
        '$dir/ca.key',
        '-CAcreateserial',
        '-out',
        certPath,
        '-days',
        '1',
        '-extfile',
        '$dir/leaf.ext'
      ],
    ];
    for (final args in steps) {
      final result = await Process.run('openssl', args);
      if (result.exitCode != 0) {
        skipReason = 'openssl unavailable: ${result.stderr}';
        return;
      }
    }
    // Pin from openssl, not this package, so a parser bug cannot hide.
    final pin = await Process.run('sh', [
      '-c',
      'openssl x509 -in "$certPath" -pubkey -noout | '
          'openssl pkey -pubin -outform der | '
          'openssl dgst -sha256 -binary | base64',
    ]);
    serverPin = (pin.stdout as String).trim();
    final serverContext = SecurityContext()
      ..useCertificateChain(certPath)
      ..usePrivateKey(keyPath);
    server = await HttpServer.bindSecure('localhost', 0, serverContext);
    server.listen((request) {
      request.response
        ..write('ok')
        ..close();
    });
  });

  tearDownAll(() async {
    if (skipReason == null) await server.close(force: true);
    await tempDir.delete(recursive: true);
  });

  SecurityContext trustingContext() =>
      SecurityContext(withTrustedRoots: false)..setTrustedCertificates(caPath);

  Future<String> get(
    CertificatePinConfig config, {
    SecurityContext? context,
    String? proxy,
  }) async {
    final client = PinnedHttpOverrides(config: config)
        .createHttpClient(context ?? trustingContext());
    if (proxy != null) client.findProxy = (_) => proxy;
    try {
      final request = await client.getUrl(
        Uri.parse('https://localhost:${server.port}/'),
      );
      final response = await request.close();
      return await response.transform(const SystemEncoding().decoder).join();
    } finally {
      client.close(force: true);
    }
  }

  test('connects when the server key matches the pin', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    final config = CertificatePinConfig(pins: {
      'localhost': [serverPin],
    });

    expect(await get(config), 'ok');
  });

  test('refuses a valid certificate whose key is not pinned', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    const config = CertificatePinConfig(pins: {
      'localhost': ['AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
    });

    await expectLater(get(config), throwsA(isA<HandshakeException>()));
  });

  test('allows a pin mismatch only when allowOnFailure is set (dev)', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    const config = CertificatePinConfig(
      pins: {
        'localhost': ['AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
      },
      allowOnFailure: true,
    );

    expect(await get(config), 'ok');
  });

  test('leaves hosts without pins to normal TLS validation', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    const config = CertificatePinConfig(pins: {
      'api.example.com': ['AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
    });

    expect(await get(config), 'ok');
  });

  test('pins a host written with upper-case letters', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    const config = CertificatePinConfig(pins: {
      'LocalHost': ['AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='],
    });

    await expectLater(get(config), throwsA(isA<HandshakeException>()));
  });

  test('refuses a host listed without any pin', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    const config = CertificatePinConfig(pins: {'localhost': []});

    await expectLater(get(config), throwsA(isA<HandshakeException>()));
  });

  test('refuses a host whose certificate asset is missing', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    TestWidgetsFlutterBinding.ensureInitialized();
    // The test binding replaces HttpClient with a fake that answers 400.
    HttpOverrides.global = null;
    final config = await CertificatePinConfig.fromAssetCertificates(
      pins: const {},
      certificateAssetPaths: const {'localhost': 'assets/missing.der'},
    );

    await expectLater(get(config), throwsA(isA<HandshakeException>()));
  });

  test('refuses an untrusted certificate even when its key is pinned',
      () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    final config = CertificatePinConfig(pins: {
      'localhost': [serverPin],
    });

    await expectLater(
      get(config, context: SecurityContext(withTrustedRoots: false)),
      throwsA(isA<HandshakeException>()),
    );
  });

  test('refuses proxied connections to a pinned host', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    final config = CertificatePinConfig(pins: {
      'localhost': [serverPin],
    });

    await expectLater(
      get(config, proxy: 'PROXY localhost:9'),
      throwsA(isA<HandshakeException>()),
    );
  });
}
