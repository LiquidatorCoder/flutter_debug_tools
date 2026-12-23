import 'network_capture/debug_network_capture_stub.dart'
    if (dart.library.io) 'network_capture/debug_network_capture_io.dart'
    as impl;

/// Starts recording `dart:io` HTTP traffic. Does nothing on the web.
void installDebugNetworkCapture() => impl.installDebugNetworkCapture();

/// Stops recording and restores the previous `HttpOverrides`.
void uninstallDebugNetworkCapture() => impl.uninstallDebugNetworkCapture();
