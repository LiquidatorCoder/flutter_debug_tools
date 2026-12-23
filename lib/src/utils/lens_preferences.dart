import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores FlutterLens settings under its own key prefix.
///
/// Storage problems (a missing plugin in a widget test, a value of another
/// type) never reach the host app: reads fall back to null and writes are
/// dropped.
class LensPreferences {
  LensPreferences._();

  static final LensPreferences instance = LensPreferences._();

  static const String _prefix = 'flutter_lens.';
  static const Duration _writeDelay = Duration(milliseconds: 300);

  SharedPreferences? _preferences;
  final Map<String, Object> _pending = <String, Object>{};
  Timer? _writeTimer;

  Future<SharedPreferences?> _load() async {
    try {
      return _preferences ??= await SharedPreferences.getInstance();
    } catch (error) {
      if (kDebugMode && error is! Error) {
        debugPrint('FlutterLens: settings are not saved ($error)');
      }
      return null;
    }
  }

  /// Returns a reader for all stored values, or null when storage is missing.
  Future<LensPreferencesReader?> read() async {
    final SharedPreferences? preferences = await _load();
    return preferences == null ? null : LensPreferencesReader._(preferences);
  }

  /// Saves [value] soon. Repeated writes, such as a slider drag, are merged.
  void write(String key, Object value) {
    _pending[key] = value;
    _writeTimer?.cancel();
    _writeTimer = Timer(_writeDelay, flush);
  }

  /// Writes pending values now.
  Future<void> flush() async {
    _writeTimer?.cancel();
    _writeTimer = null;
    if (_pending.isEmpty) {
      return;
    }
    final Map<String, Object> values = Map<String, Object>.of(_pending);
    _pending.clear();
    final SharedPreferences? preferences = await _load();
    if (preferences == null) {
      return;
    }
    try {
      for (final MapEntry<String, Object> entry in values.entries) {
        final String key = '$_prefix${entry.key}';
        switch (entry.value) {
          case final bool value:
            await preferences.setBool(key, value);
          case final double value:
            await preferences.setDouble(key, value);
          case final int value:
            await preferences.setInt(key, value);
          case final String value:
            await preferences.setString(key, value);
        }
      }
    } catch (_) {
      // Losing a debug setting is harmless.
    }
  }

  /// Forgets cached state between tests.
  void reset() {
    _writeTimer?.cancel();
    _writeTimer = null;
    _pending.clear();
    _preferences = null;
  }
}

/// Type-checked access to stored settings.
class LensPreferencesReader {
  LensPreferencesReader._(this._preferences);

  final SharedPreferences _preferences;

  /// Returns the value for [key] when it has type [T].
  ///
  /// Settings saved by FlutterLens 2.0.x had no prefix and are still read.
  T? get<T extends Object>(String key) {
    final Object? value =
        _preferences.get('${LensPreferences._prefix}$key') ?? _preferences.get(key);
    return value is T ? value : null;
  }
}
