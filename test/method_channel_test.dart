import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:window_title/src/platform/method_channel_window_title.dart';
import 'package:window_title/window_title.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = windowTitleMethodChannel;
  final List<MethodCall> calls = <MethodCall>[];

  void mock(Future<Object?>? Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return handler(call);
        });
  }

  setUp(calls.clear);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('sends setTitle with the title argument', () async {
    mock((_) async => null);
    MethodChannelWindowTitle().setTitle('Item 7');
    await pumpEventQueue();
    expect(calls, hasLength(1));
    expect(calls.single.method, 'setTitle');
    expect(calls.single.arguments, <String, Object?>{'title': 'Item 7'});
  });

  test('a missing plugin does not throw', () async {
    // No mock handler at all: the channel reports MissingPluginException.
    final platform = MethodChannelWindowTitle();
    platform.setTitle('one');
    platform.setTitle('two');
    await pumpEventQueue();
    // Reaching here without an unhandled async error is the assertion.
  });

  test('a platform error is reported, not thrown', () async {
    mock((_) async => throw PlatformException(code: 'nope'));
    final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
    final FlutterExceptionHandler? previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    MethodChannelWindowTitle().setTitle('boom');
    await pumpEventQueue();

    expect(errors, hasLength(1));
    expect(errors.single.library, 'window_title');
  });

  test('the default platform on the VM is the method channel one', () {
    expect(WindowTitlePlatform.instance, isA<MethodChannelWindowTitle>());
  });

  test('the no-op platform swallows titles', () {
    const NoopWindowTitlePlatform().setTitle('anything');
  });

  test('the whole stack reaches the channel', () async {
    mock((_) async => null);
    WindowTitlePlatform.resetInstance();
    WindowTitle.debugReset();
    addTearDown(WindowTitle.debugReset);

    setWindowTitle('My App');
    await pumpEventQueue();
    expect(calls.map((MethodCall c) => c.arguments), <Object>[
      <String, Object?>{'title': 'My App'},
    ]);
  });
}
