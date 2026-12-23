import 'package:example/src/demo_theme.dart';
import 'package:example/src/screens/home_screen.dart';
import 'package:example/src/screens/layout_screen.dart';
import 'package:example/src/screens/logs_screen.dart';
import 'package:example/src/screens/motion_screen.dart';
import 'package:example/src/screens/network_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';

class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  /// Created once. An observer made in build() would lose its route history.
  final DebugNavigatorObserver _observer = DebugNavigatorObserver();

  @override
  Widget build(BuildContext context) {
    return FlutterLens(
      // The default is debug builds only. This demo also keeps the tools in
      // profile builds, where performance numbers are meaningful.
      isEnabled: !kReleaseMode,
      builder: (BuildContext context, bool showPerformanceOverlay, Widget? child) {
        return MaterialApp(
          title: 'FlutterLens Example',
          debugShowCheckedModeBanner: false,
          showPerformanceOverlay: showPerformanceOverlay,
          navigatorObservers: <NavigatorObserver>[_observer],
          theme: demoTheme(Brightness.light),
          darkTheme: demoTheme(Brightness.dark),
          initialRoute: HomeScreen.route,
          routes: <String, WidgetBuilder>{
            HomeScreen.route: (_) => const HomeScreen(),
            LogsScreen.route: (_) => const LogsScreen(),
            NetworkScreen.route: (_) => const NetworkScreen(),
            LayoutScreen.route: (_) => const LayoutScreen(),
            MotionScreen.route: (_) => const MotionScreen(),
          },
        );
      },
    );
  }
}
