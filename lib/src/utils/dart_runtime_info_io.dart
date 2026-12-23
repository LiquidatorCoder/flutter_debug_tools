import 'dart:io';

/// Dart version of the running VM, without build details.
String getDartRuntimeVersion() {
  final String version = Platform.version;
  return version.isEmpty ? 'unknown' : version.split(' ').first;
}
