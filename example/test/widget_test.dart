import 'package:example/src/demo_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a message sent from the Logs demo shows up in FlutterLens', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const DemoApp());
    await tester.tap(find.text('Logs'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Explicit level'));
    await tester.pumpAndSettle();
    expect(DebugLogStore.instance.logs.value.single.message, 'Added directly to the store');

    // Removes the hooks that FlutterLens installed.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every demo opens', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const DemoApp());
    for (final String title in <String>['Logs', 'Network', 'Layout and color', 'Motion']) {
      await tester.tap(find.text(title));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpWidget(const SizedBox());
  });
}
