import 'package:flutter/foundation.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DebugLogStore store = DebugLogStore.instance;

  setUp(() {
    store
      ..isCapturing = true
      ..clear();
  });

  group('level inference', () {
    final Map<String, DebugLogLevel> cases = <String, DebugLogLevel>{
      'error: disk full': DebugLogLevel.error,
      '[ERROR] disk full': DebugLogLevel.error,
      'E/flutter: crash': DebugLogLevel.error,
      'warning: low battery': DebugLogLevel.warning,
      'debug: tick': DebugLogLevel.debug,
      'trace: enter': DebugLogLevel.verbose,
      'info: failed 0 of 10': DebugLogLevel.info,
      'FormatException: bad input': DebugLogLevel.error,
      'Finished with no error': DebugLogLevel.info,
      'E-mail sent': DebugLogLevel.info,
      'T-shirt added to the cart': DebugLogLevel.info,
      'user:42:name:Ada': DebugLogLevel.info,
      'Hello': DebugLogLevel.info,
    };
    cases.forEach((String message, DebugLogLevel level) {
      test('"$message" is ${level.name}', () {
        expect(DebugLogStore.inferLevel(message), level);
      });
    });
  });

  test('keeps messages with several colons intact', () {
    store.add('api:v1:users: 200');
    expect(store.logs.value.single.message, 'api:v1:users: 200');
  });

  test('strips terminal colors and drops empty messages', () {
    store
      ..add('\x1B[31mred\x1B[0m')
      ..add('  \n ');
    expect(store.logs.value.single.message, 'red');
  });

  test('keeps the newest 1000 entries and shortens huge messages', () {
    for (int i = 0; i < 1100; i++) {
      store.add('message $i');
    }
    store.add('x' * 100000);
    expect(store.logs.value, hasLength(1000));
    expect(store.logs.value.first.message, 'message 101');
    expect(store.logs.value.last.message.length, lessThan(9000));
    expect(store.logs.value.last.message, endsWith('[truncated]'));
  });

  test('notifies once for a burst of logs', () async {
    int notifications = 0;
    void listener() => notifications++;
    store.logs.addListener(listener);
    for (int i = 0; i < 50; i++) {
      store.add('message $i');
    }
    await Future<void>.delayed(Duration.zero);
    store.logs.removeListener(listener);
    expect(notifications, 1);
  });

  test('records nothing while capturing is off', () {
    store
      ..isCapturing = false
      ..add('secret');
    expect(store.logs.value, isEmpty);
  });

  group('DebugLogCapture', () {
    late FlutterExceptionHandler? original;

    setUp(() => original = FlutterError.onError);
    tearDown(() {
      DebugLogCapture.uninstall();
      FlutterError.onError = original;
    });

    test('stores a framework error once and still calls the previous handler', () {
      final List<FlutterErrorDetails> forwarded = <FlutterErrorDetails>[];
      FlutterError.onError = forwarded.add;
      DebugLogCapture.install();
      FlutterError.reportError(
        FlutterErrorDetails(exception: StateError('broken'), stack: StackTrace.current),
      );
      expect(forwarded, hasLength(1));
      final DebugLogEntry entry = store.logs.value.single;
      expect(entry.level, DebugLogLevel.error);
      expect(entry.message, contains('broken'));
      expect(entry.stackTrace, isNotNull);
    });

    test('uninstall restores the previous handler', () {
      void handler(FlutterErrorDetails details) {}
      FlutterError.onError = handler;
      DebugLogCapture.install();
      expect(FlutterError.onError, isNot(handler));
      DebugLogCapture.uninstall();
      expect(FlutterError.onError, handler);
      expect(DebugLogCapture.isInstalled, isFalse);
    });

    test('uninstall leaves a handler added on top alone', () {
      DebugLogCapture.install();
      final FlutterExceptionHandler? lens = FlutterError.onError;
      void later(FlutterErrorDetails details) {}
      FlutterError.onError = later;
      DebugLogCapture.uninstall();
      expect(FlutterError.onError, later);
      FlutterError.onError = lens;
    });

    test('runApp captures print', () async {
      await DebugLogCapture.runApp(() => print('warning: from print')); // ignore: avoid_print
      expect(store.logs.value.single.level, DebugLogLevel.warning);
    });

    test('a debugPrint message with several lines is one entry', () async {
      final DebugPrintCallback original = debugPrint;
      const String json = '{\n  "id": 1,\n  "name": "Ada"\n}';
      await DebugLogCapture.runApp(() => debugPrint(json));
      expect(store.logs.value.single.message, json);
      DebugLogCapture.uninstall();
      expect(debugPrint, original);
    });

    test('runApp(isEnabled: false) installs nothing', () async {
      await DebugLogCapture.runApp(() => debugPrintSynchronously('hidden'), isEnabled: false);
      expect(store.logs.value, isEmpty);
      expect(DebugLogCapture.isInstalled, isFalse);
    });
  });
}
