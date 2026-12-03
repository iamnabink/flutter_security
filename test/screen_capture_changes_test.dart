import 'package:flutter_mastg_security/src/flutter_mastg_security_method_channel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MethodChannelFlutterMastgSecurity platform;

  setUp(() {
    platform = MethodChannelFlutterMastgSecurity();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(platform.screenCaptureChannel, null);
  });

  void mockNativeEvents(List<Object?> events) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      platform.screenCaptureChannel,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          events.forEach(sink.success);
          sink.endOfStream();
        },
      ),
    );
  }

  test('maps native capture events to booleans', () {
    mockNativeEvents([false, true, false]);

    expect(
      platform.screenCaptureChanges,
      emitsInOrder([false, true, false, emitsDone]),
    );
  });

  test('treats unexpected native values as not captured', () {
    mockNativeEvents([null, 1, 'true']);

    expect(
      platform.screenCaptureChanges,
      emitsInOrder([false, false, false, emitsDone]),
    );
  });

  test('returns the same stream to every caller', () {
    expect(
      identical(platform.screenCaptureChanges, platform.screenCaptureChanges),
      isTrue,
    );
  });
}
