# FlutterLens example

A small app with one screen per group of tools.

```sh
cd example
flutter run
```

Tap the FlutterLens icon on the edge of the screen, then try the demos:

| Demo | Tools to try |
| --- | --- |
| Logs | Logs: search, filter, copy, stack traces |
| Network | Network: failures, retries, redacted secrets, copy as cURL |
| Layout and color | Size info, Debug paint, Color picker |
| Motion | Animation: speed, pause, curves, frame timing, motion highlights |

Where to look in the code:

- [`lib/main.dart`](lib/main.dart) starts log capture.
- [`lib/src/demo_app.dart`](lib/src/demo_app.dart) wraps the app in `FlutterLens`.
- [`lib/src/recording_client.dart`](lib/src/recording_client.dart) reports requests by hand, which
  only the web build needs.
- [`lib/src/screens/motion_screen.dart`](lib/src/screens/motion_screen.dart) opts an animation in to
  the curve override.
