## 2.1.0

A rebuild of the capture layer and the whole UI. Existing code keeps working. The minimum is now Flutter 3.35 (Dart 3.9).

**Security**

- **Secrets are hidden by default.** Authorization headers, cookies, API keys, tokens and passwords are replaced with `REDACTED` when a request is captured. They are never stored, shown or copied. Adjust this with `DebugNetworkStore.instance.redaction`.
- **`isEnabled: false` now really turns everything off.** Error hooks and HTTP hooks are removed, and captured data is cleared. Before, release builds kept recording logs and requests in memory.
- `DebugLogCapture.runApp` accepts `isEnabled` to skip capture from the first line of `main()`.

**Fixed**

- Requests made with Dio, `NetworkImage` and any client that sets `connectionTimeout`, `autoUncompress`, `badCertificateCallback` or `findProxy` no longer crash. Thanks to sinduke for [#3](https://github.com/LiquidatorCoder/flutter_debug_tools/pull/3).
- Turning on Size info no longer resets the state of your app.
- Size info no longer crashes when the inspected widget goes away.
- Failed connections and DNS errors show up in the Network Inspector.
- Response bodies are recorded no matter how the app reads the stream, and binary bodies are no longer shown as broken text.
- Logging during a build with the log viewer open no longer throws.
- The back button and the back gesture close FlutterLens first, not your screen.
- "Copied" confirmations are visible.
- Repaint rainbow colors all repaints. Before, it only covered text.
- Debug paint and the rainbow apply to the whole screen immediately.
- The system's reduced motion setting is respected.
- FPS follows the display's real refresh rate, and the frame HUD no longer causes frames of its own.
- The motion heatmap no longer turns itself off in debug builds.
- An error is one log entry with its stack trace, not two. A `debugPrint` message with several lines is one entry too.

**New**

- Search in logs and requests, with a count on every filter.
- Lists stay in place while you read. New items wait behind a "3 new logs" button.
- Copy a request as cURL, and copy the URL, headers or body one by one.
- Formatted JSON, and request details that update when the response arrives.
- The color picker freezes the screen and shows a magnifier. Drag to aim, release to pick, or cancel.
- Size info shows the widget type, constraints, position and text style. Tap again to select what is around an element.
- Curves are drawn as graphs. FPS comes with a graph of recent frames.
- Device details for macOS, Windows, Linux and web, plus refresh rate, safe area, text scale and locale.
- The tray can be dragged to either side, remembers its place, and shows a dot while a tool is active.
- The frame timing card can be dragged to any corner. Tap it to make it smaller.
- Error and failure badges in the panel, and a button to turn all tools off.
- `DebugLogEntry.stackTrace`, `DebugNetworkStore.updateRequest`, `DebugNetworkRedaction`, and `isCapturing` on both stores.

**Design and accessibility**

- New look with larger text, better contrast and 44 px touch targets.
- Sheets follow your finger and settle with a spring. Everything can be interrupted, and reduced motion is respected.
- Labels for screen readers, keyboard focus, and layouts that hold up with large text and on small phones.

**Performance**

- Using the tools no longer rebuilds your app.
- The motion heatmap reads far fewer pixels per sample.
- Logging is cheap: the list is only copied when something is listening, once per burst.
- The download is much smaller.

**Good to know**

- `DebugLogStore.logs` and `DebugNetworkStore.entries` now hold unmodifiable lists, and listeners are notified asynchronously.
- The package no longer depends on Material, so it has no deprecation warnings on Flutter 3.47 and later.

## 2.0.5

- **Fixes:** Fixed app reset behavior in the Color Picker flow and adjusted sheet height behavior.
- **UI/UX Improvements:** Applied minor Network Inspector UI refinements.
- **Example App:** Updated example app configuration and usage flow.
- **Documentation:** Added API docs and multiple README improvements/clarifications.

## 2.0.4

- **Animation Toolbox:** Added a dedicated animation debugging tool to inspect and tune motion, including global curve controls.
- **Network Inspector:** Added a new in-app inspector for network activity with a refined UI for clearer request and response details.

## 2.0.3

- **UI/UX Improvements:** Refined FlutterLens panel, logs viewer, and related debug views for better layout and usability.
- **Bug Fixes:** Fixed color overflow and marquee behavior issues in debug UI flows.
- **Visual Refresh:** Updated tool sheet/tray icon, fonts, screenshots, and image assets.
- **Documentation:** Refreshed README content and image descriptions.

## 2.0.2

- **Static Analysis Fix:** Added an explicit return type to `RenderBoxInspector.show` to satisfy `lints_core` missing type annotation checks.
- **Dependency Updates:** Upgraded `device_info_plus` to `^12.3.0`, `package_info_plus` to `^9.0.0`, and `shared_preferences` to `^2.5.4` for latest supported compatibility.

## 2.0.1

- **README Fix:** Switched branding and flow screenshots to absolute GitHub raw URLs so images render reliably on pub.dev.

## 2.0.0

- **FlutterLens Rebrand (Breaking):** Public widget API renamed from `FlutterDebugTools` to `FlutterLens`.
- **New Debug Panel UI:** Rebuilt tools panel as a modern draggable bottom sheet with:
  - frosted/glass styling
  - active state gradients
  - improved spacing and hierarchy
  - swipe-down-to-dismiss interaction
- **New Edge Tray Launcher:** Replaced old floating control with a draggable right-edge tray tab for quicker access.
- **Enhanced Color Picker Result:** Added rich color card with swatch, HEX/RGB/HSL details, and copy affordance.
- **Version Ticker:** Added animated ticker row to show app/build/runtime metadata (App, FlutterLens, Flutter, Dart, Build).
- **In-App Logs Upgrade:** Integrated `DebugLogStore` + `DebugLogCapture` pipeline for improved log capture/filtering flow.
- **Logging Dependency Cleanup:** Removed `loggy` dependency in favor of built-in FlutterLens log capture/store APIs.
- **Documentation Refresh:** Updated README with FlutterLens branding, expanded usage, screenshots flow, and feature guides.
- **Dependencies:** Added `package_info_plus` for runtime app version reporting in ticker.

## 1.0.0

- **First stable release**  
  Introducing a polished and more reliable toolset for in-app debugging and performance analysis.

## 0.0.5

- **Dependency Upgrade:** Updated `device_info_plus` to version `11.1.1` for improved device information support and compatibility.

## 0.0.4

- **New Feature:** Added a "Size Info" tool to visualize and debug layout dimensions directly in the app.

## 0.0.3

- **New Feature:** Introduced screen details overlay, allowing you to quickly identify which screen (route) is currently being displayed.

## 0.0.2

- **New Feature:** Added a device details overlay, providing instant insights into the device model, OS version, and other environmental information.

## 0.0.1

- **Initial Release:**  
  Kickstarted the project with a suite of six in-app debugging tools, including:

  - **Debug Paint:** Visualize widget boundaries, padding, and layout.
  - **Performance Overlay:** Monitor FPS, frame render time, and rasterization.
  - **Layer Bounds:** Identify how widgets are composed into layers.
  - **Debug Log:** View logs right in the app, without attaching external tooling.
  - **Repaint Rainbow:** Detect frequent rebuilds by highlighting repaint regions with changing colors.
  - **Color Picker:** Grab color values directly from UI elements.

  Supports both Android and iOS for on-device debugging, without the need for separate environments or complex setup.
