/// The Dart version is only known at build time on this platform.
String getDartRuntimeVersion() =>
    const String.fromEnvironment('FLUTTER_DART_VERSION', defaultValue: 'web');
