import 'package:example/src/demo_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';

Future<void> main() async {
  // Starts the app and records print, debugPrint and uncaught errors.
  await DebugLogCapture.runApp(() {
    debugPrint('info: Example started');
    runApp(const DemoApp());
  });
}
