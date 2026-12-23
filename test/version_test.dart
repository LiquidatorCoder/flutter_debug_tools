import 'dart:io';

import 'package:flutter_debug_tools/src/flutter_debug_tools_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the version shown in the panel matches pubspec.yaml and the changelog', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final String? version = RegExp(
      r'^version: (\S+)$',
      multiLine: true,
    ).firstMatch(pubspec)?.group(1);
    expect(flutterDebugToolsVersion, version);
    expect(File('CHANGELOG.md').readAsStringSync(), contains('## $version'));
  });
}
