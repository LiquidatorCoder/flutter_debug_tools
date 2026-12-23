import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/view/render_box_inspector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

int _appBuilds = 0;

/// App with a counter, a second route and a fixed-size box.
class _App extends StatelessWidget {
  const _App({this.observer});

  final NavigatorObserver? observer;

  @override
  Widget build(BuildContext context) {
    _appBuilds++;
    return WidgetsApp(
      color: const Color(0xFF000000),
      navigatorObservers: <NavigatorObserver>[?observer],
      initialRoute: '/',
      onGenerateRoute: (RouteSettings settings) => PageRouteBuilder<void>(
        settings: settings,
        pageBuilder: (_, _, _) => settings.name == '/' ? const _Counter() : const Text('Second'),
      ),
    );
  }
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          GestureDetector(
            onTap: () => setState(() => _count++),
            child: SizedBox(width: 120, height: 40, child: Text('Count $_count')),
          ),
          GestureDetector(
            onTap: () => Navigator.of(context).pushNamed('/second'),
            child: const Text('Open second'),
          ),
        ],
      ),
    );
  }
}

Widget _lens({bool isEnabled = true, NavigatorObserver? observer}) => FlutterLens(
  isEnabled: isEnabled,
  builder: (BuildContext context, bool showPerformanceOverlay, Widget? child) =>
      _App(observer: observer),
);

Future<void> _openPanel(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Open FlutterLens'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// The version ticker never stops, so `pumpAndSettle` cannot be used while the
/// panel is open.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

Future<bool> _systemBack(WidgetTester tester) async {
  final bool handled = await tester.binding.handlePopRoute();
  await _settle(tester);
  return handled;
}

void main() {
  final LensController controller = LensController.instance;
  final List<String> copied = <String>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    controller.reset();
    DebugLogStore.instance.clear();
    DebugNetworkStore.instance.clear();
    _appBuilds = 0;
    copied.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map<Object?, Object?>)['text']! as String);
        }
        return null;
      },
    );
  });

  group('app state', () {
    testWidgets('survives every tool and turning FlutterLens off and on', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_lens());
      await tester.tap(find.text('Count 0'));
      await tester.pump();
      expect(find.text('Count 1'), findsOneWidget);

      controller
        ..setSizeInspector(true)
        ..togglePerformanceOverlay()
        ..toggleScreenName()
        ..setAnimation(const AnimationSettings(speed: 0.5, isPaused: true, isReduced: true));
      await _settle(tester);
      expect(find.text('Count 1'), findsOneWidget);
      controller.resetTools();
      await _settle(tester);

      await tester.pumpWidget(_lens(isEnabled: false));
      expect(find.text('Count 1'), findsOneWidget);
      await tester.pumpWidget(_lens());
      expect(find.text('Count 1'), findsOneWidget);
    });

    testWidgets('opening tools and changing routes does not rebuild the app', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_lens(observer: DebugNavigatorObserver()));
      await tester.pumpAndSettle();
      final int builds = _appBuilds;
      await _openPanel(tester);
      controller.openPage(LensPage.logs);
      await _settle(tester);
      await _systemBack(tester);
      await _systemBack(tester);
      await tester.tap(find.text('Open second'));
      await tester.pumpAndSettle();
      expect(controller.state.value.currentScreen, '/second');
      expect(_appBuilds, builds);
    });
  });

  testWidgets('disabled: no hooks, no UI, no captured data', (WidgetTester tester) async {
    final FlutterExceptionHandler? handler = FlutterError.onError;
    final HttpOverrides? overrides = HttpOverrides.current;
    DebugLogStore.instance.add('from startup');
    await tester.pumpWidget(_lens(isEnabled: false));

    expect(FlutterError.onError, handler);
    expect(HttpOverrides.current, overrides);
    expect(DebugLogStore.instance.logs.value, isEmpty);
    DebugLogStore.instance.add('later');
    expect(DebugLogStore.instance.logs.value, isEmpty);
    expect(find.bySemanticsLabel('Open FlutterLens'), findsNothing);
  });

  testWidgets('system back closes FlutterLens before the app route', (WidgetTester tester) async {
    await tester.pumpWidget(_lens());
    await tester.tap(find.text('Open second'));
    await tester.pumpAndSettle();
    await _openPanel(tester);
    await tester.tap(find.text('Logs'));
    await _settle(tester);
    expect(controller.state.value.page, LensPage.logs);

    expect(await _systemBack(tester), isTrue);
    expect(controller.state.value.page, isNull);
    expect(await _systemBack(tester), isTrue);
    expect(controller.state.value.isPanelOpen, isFalse);
    expect(find.text('Second'), findsOneWidget);
    await _systemBack(tester);
    expect(find.text('Second'), findsNothing);
  });

  testWidgets('global switches go back to normal when FlutterLens leaves', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_lens());
    await tester.pump();
    controller.setAnimation(const AnimationSettings(speed: 0.5));
    expect(timeDilation, 2);
    await tester.pumpWidget(const SizedBox());
    expect(timeDilation, 1);
  });

  testWidgets('settings are restored on the next start', (WidgetTester tester) async {
    await tester.pumpWidget(_lens());
    await tester.pump();
    controller
      ..toggleScreenName()
      ..setTrayPosition(isLeft: true, fraction: 0.8);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));

    controller.reset();
    await tester.pumpWidget(_lens());
    await _settle(tester);
    expect(controller.state.value.screenName, isTrue);
    expect(controller.trayPosition, (isLeft: true, fraction: 0.8));
  });

  testWidgets('the tray can be dragged to the other edge', (WidgetTester tester) async {
    await tester.pumpWidget(_lens());
    await tester.pump();
    final Finder tray = find.bySemanticsLabel('Open FlutterLens');
    expect(tester.getCenter(tray).dx, greaterThan(400));
    await tester.drag(tray, const Offset(-600, 100));
    await tester.pumpAndSettle();
    expect(tester.getCenter(tray).dx, lessThan(100));
    expect(controller.state.value.isPanelOpen, isFalse);
  });

  testWidgets('the frame HUD can be moved to another corner and made smaller', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_lens());
    controller.setAnimation(const AnimationSettings(showFrameTiming: true));
    await _settle(tester);
    final Finder hud = find.bySemanticsLabel('Frame timing');
    final double fullWidth = tester.getSize(hud).width;
    expect(tester.getTopRight(hud), const Offset(788, 12));
    await tester.drag(hud, const Offset(-500, 400));
    await _settle(tester);
    expect(tester.getBottomLeft(hud), const Offset(12, 588));
    await tester.tap(hud);
    await _settle(tester);
    expect(tester.getSize(hud).width, lessThan(fullWidth));
  });

  testWidgets('dragging the panel down closes it', (WidgetTester tester) async {
    await tester.pumpWidget(_lens());
    await _openPanel(tester);
    await tester.drag(find.text('FlutterLens').first, const Offset(0, 500));
    await _settle(tester);
    expect(controller.state.value.isPanelOpen, isFalse);
  });

  group('logs', () {
    testWidgets('can be filtered, searched and copied', (WidgetTester tester) async {
      await tester.pumpWidget(_lens());
      DebugLogStore.instance
        ..add('error: disk full')
        ..add('info: ready');
      controller.openPage(LensPage.logs);
      await _settle(tester);
      expect(find.text('disk full'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'disk');
      await _settle(tester);
      expect(find.text('ready'), findsNothing);

      await tester.tap(find.text('disk full').last);
      await _settle(tester);
      expect(copied.single, contains('ERROR: error: disk full'));
      expect(find.text('Log copied'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Log copied'), findsNothing);
    });

    testWidgets('logging while the app builds is safe with the page open', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_lens());
      controller.openPage(LensPage.logs);
      await _settle(tester);
      await tester.pumpWidget(
        FlutterLens(
          isEnabled: true,
          builder: (_, _, _) {
            DebugLogStore.instance.add('info: built');
            return const _App();
          },
        ),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('built'), findsOneWidget);
    });

    testWidgets('new logs do not move the list while reading', (WidgetTester tester) async {
      await tester.pumpWidget(_lens());
      for (int i = 0; i < 60; i++) {
        DebugLogStore.instance.add('message $i');
      }
      controller.openPage(LensPage.logs);
      await _settle(tester);
      await tester.drag(find.text('message 55'), const Offset(0, -300));
      await _settle(tester);
      final double before = tester.getTopLeft(find.text('message 50')).dy;
      DebugLogStore.instance.add('latest');
      await _settle(tester);
      expect(tester.getTopLeft(find.text('message 50')).dy, before);
      await tester.tap(find.text('1 new log'));
      await _settle(tester);
      expect(find.text('latest'), findsOneWidget);
    });
  });

  testWidgets('open request details update when the response arrives', (WidgetTester tester) async {
    await tester.pumpWidget(_lens());
    final String id = DebugNetworkStore.instance.startRequest(
      method: 'GET',
      url: Uri.parse('https://a.dev/users'),
      requestHeaders: const <String, String>{},
    );
    controller.openPage(LensPage.network);
    await _settle(tester);
    await tester.tap(find.text('/users'));
    await _settle(tester);
    DebugNetworkStore.instance.completeRequest(
      id: id,
      statusCode: 200,
      responseBody: '{"name":"Ada"}',
    );
    await _settle(tester);
    expect(find.text('{\n  "name": "Ada"\n}'), findsOneWidget);
    await tester.tap(find.text('Copy cURL'));
    await _settle(tester);
    expect(copied.single, "curl -X 'GET' 'https://a.dev/users'");
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('every page and the panel fit a small phone with large text', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(_lens());
    DebugLogStore.instance.add('error: ${'long ' * 200}');
    DebugNetworkStore.instance.startRequest(
      method: 'DELETE',
      url: Uri.parse('https://a-very-long-host-name.example.dev/${'segment/' * 20}'),
      requestHeaders: const <String, String>{},
    );
    controller.finishColorPicker(const Color(0xFF123456));
    await _settle(tester);
    for (final LensPage page in LensPage.values) {
      controller.openPage(page);
      await _settle(tester);
      controller.closePage();
      await _settle(tester);
    }
    expect(tester.takeException(), isNull);
  });

  group('size inspector', () {
    testWidgets('measures the tapped element and blocks the app', (WidgetTester tester) async {
      await tester.pumpWidget(_lens());
      controller.setSizeInspector(true);
      await _settle(tester);
      await tester.tap(find.text('Count 0'), warnIfMissed: false);
      await _settle(tester);
      expect(find.text('Count 0'), findsOneWidget);
      expect(find.text('120 × 40'), findsOneWidget);

      // The same spot again selects what is around it.
      await tester.tapAt(tester.getCenter(find.text('Count 0')));
      await _settle(tester);
      expect(find.text('120 × 40'), findsNothing);

      await tester.tap(find.text('Done'));
      await _settle(tester);
      await tester.tap(find.text('Count 0'));
      await _settle(tester);
      expect(find.text('Count 1'), findsOneWidget);
    });

    testWidgets('keeps working after the selected element is gone', (WidgetTester tester) async {
      await tester.pumpWidget(_lens());
      controller.setSizeInspector(true);
      await _settle(tester);
      await tester.tap(find.text('Open second'), warnIfMissed: false);
      await _settle(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pushReplacementNamed('/second').ignore();
      await _settle(tester);
      controller.setSizeInspector(false);
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(RenderBoxInspector), findsOneWidget);
    });
  });

  testWidgets('the color picker returns the color under the finger', (WidgetTester tester) async {
    await tester.pumpWidget(_lens());
    await tester.runAsync(() async {
      controller.startColorPicker();
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();
    await tester.tapAt(const Offset(20, 20));
    await _settle(tester);
    expect(controller.state.value.pickedColor, const Color(0xFFFFFFFF));
    expect(find.text('#FFFFFF'), findsOneWidget);
  });

  testWidgets('reduced motion adds to the system setting and never removes it', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(_lens());
    await tester.pump();
    expect(MediaQuery.disableAnimationsOf(tester.element(find.text('Count 0'))), isTrue);
  });
}
