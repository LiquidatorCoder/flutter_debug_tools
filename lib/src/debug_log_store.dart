import 'dart:async';
import 'dart:collection';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_debug_tools/src/debug_network_capture.dart';
import 'package:flutter_debug_tools/src/utils/bounded_list_notifier.dart';

/// Severity levels used by [DebugLogEntry] and [DebugLogStore].
enum DebugLogLevel {
  /// Very chatty output, such as traces.
  verbose,

  /// Diagnostic output that is only useful while debugging.
  debug,

  /// Regular informational output. The default when no level is recognised.
  info,

  /// Something unexpected that the app recovered from.
  warning,

  /// A failure or an uncaught exception.
  error,
}

/// A single captured log row with message, severity, and timestamp.
@immutable
class DebugLogEntry {
  /// Creates a log entry snapshot.
  const DebugLogEntry({
    required this.message,
    required this.level,
    required this.timestamp,
    this.stackTrace,
  });

  /// Text payload captured from print/error handlers.
  final String message;

  /// Severity inferred from message content or provided explicitly.
  final DebugLogLevel level;

  /// Time when this entry was added to the store.
  final DateTime timestamp;

  /// Stack trace attached to an error, if one was captured.
  final String? stackTrace;
}

/// In-memory log buffer used by FlutterLens log viewer.
///
/// Logs stay in memory only. They are never written to disk or sent anywhere.
class DebugLogStore {
  DebugLogStore._();

  /// Singleton instance shared by FlutterLens internals and app code.
  static final DebugLogStore instance = DebugLogStore._();

  static const int _maxLogs = 1000;
  static const int _maxMessageLength = 8 * 1024;
  static const int _levelScanLength = 300;

  final BoundedListNotifier<DebugLogEntry> _logs = BoundedListNotifier<DebugLogEntry>(_maxLogs);

  /// Whether new entries are recorded.
  ///
  /// `FlutterLens(isEnabled: false)` switches this off and clears the buffer,
  /// so a release build does not keep logs in memory.
  bool isCapturing = true;

  /// Reactive list of currently captured log entries, oldest first.
  ///
  /// Listeners are notified asynchronously, once per burst of logs.
  ValueNotifier<List<DebugLogEntry>> get logs => _logs;

  /// Adds a log message to the store.
  ///
  /// If [level] is omitted, a best-effort level is inferred from [message].
  void add(String message, {DebugLogLevel? level, StackTrace? stackTrace}) {
    if (!isCapturing) {
      return;
    }
    final String normalized = _normalize(message);
    if (normalized.isEmpty) {
      return;
    }
    final String? trace = stackTrace == null ? null : _normalize(stackTrace.toString());
    _logs.add(
      DebugLogEntry(
        message: normalized,
        level: level ?? inferLevel(normalized),
        timestamp: DateTime.now(),
        stackTrace: trace == null || trace.isEmpty ? null : trace,
      ),
    );
  }

  /// Adds an error and its stack trace as one `error`-level log entry.
  void addError(Object error, StackTrace stackTrace) {
    add(_describe(error), level: DebugLogLevel.error, stackTrace: stackTrace);
  }

  /// Clears all currently captured entries.
  void clear() => _logs.clear();

  /// Read-only snapshot view of [logs].
  UnmodifiableListView<DebugLogEntry> get entries =>
      UnmodifiableListView<DebugLogEntry>(logs.value);

  static final RegExp _ansiEscape = RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]');
  static final RegExp _levelPrefix = RegExp(
    r'^[^A-Za-z0-9]*(?:'
    r'(fatal|severe|error|err|warning|warn|info|debug|verbose|trace)\s*[\]\)/:|\-]'
    r'|([ewidv])[/\]:])',
    caseSensitive: false,
  );
  static final RegExp _errorWord = RegExp(
    r'(?<!\bno )(?<!\bwithout )(\b(error|fatal)\b|exception\b)',
    caseSensitive: false,
  );
  static final RegExp _warningWord = RegExp(r'\bwarn(ing)?\b', caseSensitive: false);

  /// Guesses the severity of [message] from a level prefix or from keywords.
  @visibleForTesting
  static DebugLogLevel inferLevel(String message) {
    final String head = message.length > _levelScanLength
        ? message.substring(0, _levelScanLength)
        : message;

    final RegExpMatch? match = _levelPrefix.firstMatch(head);
    switch ((match?.group(1) ?? match?.group(2))?.toLowerCase()) {
      case 'fatal' || 'severe' || 'error' || 'err' || 'e':
        return DebugLogLevel.error;
      case 'warning' || 'warn' || 'w':
        return DebugLogLevel.warning;
      case 'info' || 'i':
        return DebugLogLevel.info;
      case 'debug' || 'd':
        return DebugLogLevel.debug;
      case 'verbose' || 'trace' || 'v':
        return DebugLogLevel.verbose;
    }
    if (_errorWord.hasMatch(head)) {
      return DebugLogLevel.error;
    }
    if (_warningWord.hasMatch(head)) {
      return DebugLogLevel.warning;
    }
    return DebugLogLevel.info;
  }

  static String _normalize(String value) {
    String result = value.length > _maxMessageLength
        ? '${value.substring(0, _maxMessageLength)}\n...[truncated]'
        : value;
    if (result.contains('\x1B')) {
      result = result.replaceAll(_ansiEscape, '');
    }
    return result.trim();
  }

  static String _describe(Object error) {
    try {
      return error.toString();
    } catch (_) {
      return 'Unprintable ${error.runtimeType}';
    }
  }
}

/// Hooks framework and zone-level logging into [DebugLogStore].
class DebugLogCapture {
  DebugLogCapture._();

  static bool _isInstalled = false;
  static bool _isPresentingError = false;
  static FlutterExceptionHandler? _previousFlutterErrorHandler;
  static ErrorCallback? _previousPlatformErrorHandler;
  static DebugPrintCallback? _previousDebugPrint;

  /// Whether the error hooks are currently installed.
  static bool get isInstalled => _isInstalled;

  /// Installs Flutter/framework error hooks once for the current process.
  ///
  /// Handlers that were already set keep being called.
  static void install() {
    if (_isInstalled) {
      return;
    }

    _isInstalled = true;
    _previousFlutterErrorHandler = FlutterError.onError;
    _previousPlatformErrorHandler = PlatformDispatcher.instance.onError;
    FlutterError.onError = _handleFlutterError;
    PlatformDispatcher.instance.onError = _handlePlatformError;
  }

  /// Removes the hooks added by [install] and restores the previous handlers.
  ///
  /// A handler that the app installed on top of FlutterLens is left alone.
  static void uninstall() {
    if (_previousDebugPrint != null && debugPrint == _captureDebugPrint) {
      debugPrint = _previousDebugPrint!;
      _previousDebugPrint = null;
    }
    if (!_isInstalled) {
      return;
    }
    if (FlutterError.onError != _handleFlutterError ||
        PlatformDispatcher.instance.onError != _handlePlatformError) {
      return;
    }
    FlutterError.onError = _previousFlutterErrorHandler;
    PlatformDispatcher.instance.onError = _previousPlatformErrorHandler;
    _previousFlutterErrorHandler = null;
    _previousPlatformErrorHandler = null;
    _isInstalled = false;
  }

  /// Stores a [debugPrint] message as one entry.
  ///
  /// Flutter prints such a message line by line and partly later, so capturing
  /// the printed lines would turn formatted JSON into dozens of entries.
  static void _captureDebugPrint(String? message, {int? wrapWidth}) {
    if (message != null && !_isPresentingError) {
      DebugLogStore.instance.add(message);
    }
    runZoned(
      () => (_previousDebugPrint ?? debugPrintThrottled)(message, wrapWidth: wrapWidth),
      zoneValues: <Object?, Object?>{_isAlreadyCaptured: true},
    );
  }

  static final Object _isAlreadyCaptured = Object();

  static void _handleFlutterError(FlutterErrorDetails details) {
    DebugLogStore.instance.add(
      details.exceptionAsString(),
      level: DebugLogLevel.error,
      stackTrace: details.stack,
    );
    // The default handler prints a long report. It is already stored above as
    // one entry, so the printed copy is not captured a second time.
    _withoutPrintCapture(() {
      final FlutterExceptionHandler? previous = _previousFlutterErrorHandler;
      if (previous != null) {
        previous(details);
      } else {
        FlutterError.presentError(details);
      }
    });
  }

  static bool _handlePlatformError(Object error, StackTrace stackTrace) {
    DebugLogStore.instance.addError(error, stackTrace);
    return _previousPlatformErrorHandler?.call(error, stackTrace) ?? false;
  }

  /// Runs app bootstrap in a guarded zone that captures `print` and uncaught errors.
  ///
  /// Typically used in `main()` to enable in-app log collection before `runApp`.
  /// It also starts network capture, so HTTP clients created during startup are
  /// visible in the Network Inspector.
  ///
  /// Pass `isEnabled: kDebugMode` to skip every hook outside debug builds.
  static Future<void> runApp(FutureOr<void> Function() appRunner, {bool isEnabled = true}) async {
    if (!isEnabled) {
      DebugLogStore.instance
        ..isCapturing = false
        ..clear();
      await appRunner();
      return;
    }

    install();
    installDebugNetworkCapture();
    if (debugPrint != _captureDebugPrint) {
      _previousDebugPrint = debugPrint;
      debugPrint = _captureDebugPrint;
    }

    await runZonedGuarded(
      () async {
        await appRunner();
      },
      (Object error, StackTrace stackTrace) {
        DebugLogStore.instance.addError(error, stackTrace);
        _withoutPrintCapture(() => _printErrorToConsole(error, stackTrace));
      },
      zoneSpecification: ZoneSpecification(
        print: (Zone self, ZoneDelegate parent, Zone zone, String line) {
          if (!_isPresentingError && zone[_isAlreadyCaptured] != true) {
            DebugLogStore.instance.add(line);
          }
          parent.print(zone, line);
        },
      ),
    );
  }

  static void _withoutPrintCapture(VoidCallback callback) {
    final bool wasPresenting = _isPresentingError;
    _isPresentingError = true;
    try {
      callback();
    } finally {
      _isPresentingError = wasPresenting;
    }
  }

  static void _printErrorToConsole(Object error, StackTrace stackTrace) {
    FlutterError.dumpErrorToConsole(
      FlutterErrorDetails(exception: error, stack: stackTrace),
      forceReport: true,
    );
  }
}
