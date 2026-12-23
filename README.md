![FlutterLens](https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/image.png)

<p align="center">
  <b>Debug your Flutter app from inside the app.</b><br>
  Logs, network, layout, colors, animations, performance and device details, on the device in your hand.
</p>

<p align="center">
  <a href="https://pub.dev/packages/flutter_debug_tools"><img src="https://img.shields.io/pub/v/flutter_debug_tools.svg" alt="Pub version"></a>
  <a href="https://github.com/LiquidatorCoder/flutter_debug_tools/actions/workflows/ci.yml"><img src="https://github.com/LiquidatorCoder/flutter_debug_tools/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-red" alt="MIT license"></a>
</p>

| Tools | Logs | Network |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/flow/panel.png" alt="Tool panel" width="250"> | <img src="https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/flow/logs.png" alt="Log viewer" width="250"> | <img src="https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/flow/network.png" alt="Network Inspector" width="250"> |
| **Request details** | **Size info** | **Animation** |
| <img src="https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/flow/request.png" alt="Request details" width="250"> | <img src="https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/flow/size.png" alt="Size info" width="250"> | <img src="https://raw.githubusercontent.com/LiquidatorCoder/flutter_debug_tools/main/screenshots/flow/animation.png" alt="Animation Toolbox" width="250"> |

## Install

```sh
flutter pub add flutter_debug_tools
```

Needs Flutter 3.35 or later.

## Set up

```dart
import 'package:flutter/material.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';

Future<void> main() async {
  await DebugLogCapture.runApp(() => runApp(const MyApp()));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _observer = DebugNavigatorObserver();

  @override
  Widget build(BuildContext context) {
    return FlutterLens(
      builder: (context, showPerformanceOverlay, child) => MaterialApp(
        showPerformanceOverlay: showPerformanceOverlay,
        navigatorObservers: [_observer],
        home: const HomeScreen(),
      ),
    );
  }
}
```

Run the app and tap the icon on the edge of the screen. Drag the icon if it is in the way.

Only `FlutterLens` is required:

- `DebugLogCapture.runApp` adds `print` and `debugPrint` output to the log viewer.
- `DebugNavigatorObserver` adds the route name. Create it once and not in `build`.

If your `main` calls `WidgetsFlutterBinding.ensureInitialized()`, do that inside the `DebugLogCapture.runApp` callback. Flutter wants it in the same zone as `runApp`.

## Tools

| Tool | What it does |
| --- | --- |
| **Logs** | Search, filter and copy logs. Errors include their stack trace. |
| **Network** | Requests with status, timing, headers, bodies, failures and retries. Copy as cURL. |
| **Animation** | Change speed, pause, preview reduced motion, override curves, show frame timing and highlight motion. |
| **Color picker** | Magnifier over a frozen frame. Gives HEX, RGB and HSL. |
| **Device** | Model, OS, display, safe area, text scale, locale and hardware. |
| **Debug paint** | Flutter's layout guides. |
| **Size info** | Tap an element to see its size, spacing, constraints and text style. Tap again for its parent. |
| **Repaint rainbow** | Changes the border color of a layer each time it repaints. |
| **Perf overlay** | Flutter's performance overlay. |
| **Screen name** | Name of the current route. |

Debug paint and Repaint rainbow exist only in debug builds. That is a Flutter limitation.

## Release builds

`FlutterLens` is on in debug builds only, because `isEnabled` defaults to `kDebugMode`. When it is off, your app is returned as is: no hooks are installed and nothing is recorded.

To use the tools in a staging build, pass your own flag to both:

```dart
const showLens = bool.fromEnvironment('LENS', defaultValue: kDebugMode);

DebugLogCapture.runApp(() => runApp(const MyApp()), isEnabled: showLens);

FlutterLens(isEnabled: showLens, builder: ...);
```

## Privacy

Logs and requests stay in memory. They are never written to disk or sent anywhere.

Secrets in requests are replaced with `REDACTED` before they are stored. This covers common authorization headers, cookies, API keys, tokens and passwords in headers, URLs, and JSON, form or multipart bodies. Add your own names:

```dart
DebugNetworkStore.instance.redaction = const DebugNetworkRedaction(
  headers: {...DebugNetworkRedaction.defaultHeaders, 'x-session-id'},
  bodyFields: {...DebugNetworkRedaction.defaultFields, 'iban'},
);
```

`DebugNetworkRedaction.none` turns this off. Logs are not redacted, so avoid printing secrets.

## Network capture

Everything that uses `dart:io` is recorded, including `package:http`, Dio and `Image.network`.

Browsers and native HTTP stacks (`cronet_http`, `cupertino_http`) have no such hook. Report their requests yourself:

```dart
final store = DebugNetworkStore.instance;
final id = store.startRequest(method: 'GET', url: url, requestHeaders: headers);
// ...
store.completeRequest(id: id, statusCode: 200, responseBody: body);
// or
store.failRequest(id: id, error: '$error');
```

The example has a [ready-made wrapper for `package:http`](https://github.com/LiquidatorCoder/flutter_debug_tools/blob/main/example/lib/src/recording_client.dart).

## Add your own logs

```dart
DebugLogStore.instance.add('Sync finished', level: DebugLogLevel.debug);
DebugLogStore.instance.addError(error, stackTrace);
```

Without a level, FlutterLens guesses it from words such as `warning:` or `error:`.

## Override curves

Flutter has no global switch for curves, so animations opt in:

```dart
AnimatedContainer(
  duration: const Duration(milliseconds: 300),
  curve: FlutterLensAnimationCurveScope.resolve(context, Curves.easeOut),
)
```

Without an override, or without FlutterLens, this returns the curve you pass in.

## Help

[Report a bug or ask for a feature](https://github.com/LiquidatorCoder/flutter_debug_tools/issues/new). Pull requests are welcome.

Icons are from [Material Icons](https://github.com/google/material-design-icons) by Google. The font is [DM Sans](https://github.com/googlefonts/dm-fonts).

## License

[MIT](LICENSE)
