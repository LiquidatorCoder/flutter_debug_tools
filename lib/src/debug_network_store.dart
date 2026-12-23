import 'package:flutter/foundation.dart';
import 'package:flutter_debug_tools/src/debug_network_redaction.dart';
import 'package:flutter_debug_tools/src/utils/bounded_list_notifier.dart';

/// Lifecycle of a captured request.
enum DebugNetworkRequestState {
  /// The request was sent and no response has arrived yet.
  pending,

  /// A response with a status code below 400 arrived.
  success,

  /// The request failed, or the status code was 400 or higher.
  failure,
}

/// One HTTP request and its response, as shown in the Network Inspector.
@immutable
class DebugNetworkEntry {
  /// Creates a request snapshot.
  const DebugNetworkEntry({
    required this.id,
    required this.method,
    required this.url,
    required this.startedAt,
    required this.state,
    this.endedAt,
    this.statusCode,
    this.requestHeaders = const <String, String>{},
    this.responseHeaders = const <String, String>{},
    this.requestBody,
    this.responseBody,
    this.error,
    this.retryCount = 0,
  });

  /// Identifier returned by [DebugNetworkStore.startRequest].
  final String id;

  /// Upper-case HTTP method.
  final String method;

  /// Requested URL, with secrets hidden by [DebugNetworkStore.redaction].
  final Uri url;

  /// When the request started.
  final DateTime startedAt;

  /// When the response finished or the request failed.
  final DateTime? endedAt;

  /// Current lifecycle state.
  final DebugNetworkRequestState state;

  /// HTTP status code, once known.
  final int? statusCode;

  /// Headers sent with the request.
  final Map<String, String> requestHeaders;

  /// Headers received with the response.
  final Map<String, String> responseHeaders;

  /// Captured request payload, possibly truncated.
  final String? requestBody;

  /// Captured response payload, possibly truncated.
  final String? responseBody;

  /// Failure description, if the request failed.
  final String? error;

  /// How many failed attempts of the same request came right before this one.
  final int retryCount;

  /// Time between start and end, or null while pending.
  Duration? get duration => endedAt?.difference(startedAt);

  /// Returns a copy with the given fields replaced.
  DebugNetworkEntry copyWith({
    DateTime? endedAt,
    DebugNetworkRequestState? state,
    int? statusCode,
    Map<String, String>? requestHeaders,
    Map<String, String>? responseHeaders,
    Object? requestBody = _sentinel,
    Object? responseBody = _sentinel,
    Object? error = _sentinel,
  }) {
    return DebugNetworkEntry(
      id: id,
      method: method,
      url: url,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      state: state ?? this.state,
      statusCode: statusCode ?? this.statusCode,
      requestHeaders: requestHeaders ?? this.requestHeaders,
      responseHeaders: responseHeaders ?? this.responseHeaders,
      requestBody: identical(requestBody, _sentinel) ? this.requestBody : requestBody as String?,
      responseBody: identical(responseBody, _sentinel)
          ? this.responseBody
          : responseBody as String?,
      error: identical(error, _sentinel) ? this.error : error as String?,
      retryCount: retryCount,
    );
  }
}

/// In-memory buffer of HTTP requests used by the Network Inspector.
///
/// `dart:io` traffic is recorded automatically. For other clients (for example
/// on the web), call [startRequest] and then [completeRequest] or [failRequest].
class DebugNetworkStore {
  DebugNetworkStore._();

  /// Singleton instance shared by FlutterLens internals and app code.
  static final DebugNetworkStore instance = DebugNetworkStore._();

  static const int _maxEntries = 200;
  static const int _maxPayloadLength = 64 * 1024;

  final BoundedListNotifier<DebugNetworkEntry> _entries = BoundedListNotifier<DebugNetworkEntry>(
    _maxEntries,
  );

  int _nextId = 1;

  /// Whether new requests are recorded.
  ///
  /// `FlutterLens(isEnabled: false)` switches this off and clears the buffer,
  /// so a release build does not keep payloads in memory.
  bool isCapturing = true;

  /// Hides secrets before a request is stored. See [DebugNetworkRedaction].
  DebugNetworkRedaction redaction = const DebugNetworkRedaction();

  /// Reactive list of captured requests, oldest first.
  ///
  /// Listeners are notified asynchronously, once per burst of changes.
  ValueNotifier<List<DebugNetworkEntry>> get entries => _entries;

  /// Records the start of a request and returns its id.
  String startRequest({
    required String method,
    required Uri url,
    required Map<String, String> requestHeaders,
    String? requestBody,
  }) {
    final String id = (_nextId++).toString();
    if (!isCapturing) {
      return id;
    }

    final String upperMethod = method.toUpperCase();
    final Uri safeUrl = redaction.redactUrl(url);
    _entries.add(
      DebugNetworkEntry(
        id: id,
        method: upperMethod,
        url: safeUrl,
        startedAt: DateTime.now(),
        state: DebugNetworkRequestState.pending,
        requestHeaders: redaction.redactHeaders(requestHeaders),
        requestBody: _preparePayload(requestBody),
        retryCount: _retryCountFor(upperMethod, safeUrl),
      ),
    );
    return id;
  }

  /// Adds details that became known after [startRequest].
  void updateRequest({
    required String id,
    Map<String, String>? requestHeaders,
    String? requestBody,
  }) {
    _updateEntry(id, (DebugNetworkEntry entry) {
      return entry.copyWith(
        requestHeaders: requestHeaders == null ? null : redaction.redactHeaders(requestHeaders),
        requestBody: requestBody == null ? entry.requestBody : _preparePayload(requestBody),
      );
    });
  }

  /// Records a response. A [statusCode] of 400 or higher counts as a failure.
  void completeRequest({
    required String id,
    int? statusCode,
    Map<String, String>? responseHeaders,
    String? responseBody,
  }) {
    _updateEntry(id, (DebugNetworkEntry entry) {
      final bool failed = (statusCode ?? 0) >= 400;
      return entry.copyWith(
        endedAt: DateTime.now(),
        statusCode: statusCode,
        state: failed ? DebugNetworkRequestState.failure : DebugNetworkRequestState.success,
        responseHeaders: responseHeaders == null ? null : redaction.redactHeaders(responseHeaders),
        responseBody: responseBody == null ? entry.responseBody : _preparePayload(responseBody),
        error: failed ? 'HTTP $statusCode' : null,
      );
    });
  }

  /// Records a request that did not produce a usable response.
  void failRequest({
    required String id,
    required String error,
    int? statusCode,
    Map<String, String>? responseHeaders,
    String? responseBody,
  }) {
    _updateEntry(id, (DebugNetworkEntry entry) {
      return entry.copyWith(
        endedAt: DateTime.now(),
        state: DebugNetworkRequestState.failure,
        statusCode: statusCode,
        responseHeaders: responseHeaders == null ? null : redaction.redactHeaders(responseHeaders),
        responseBody: responseBody == null ? entry.responseBody : _preparePayload(responseBody),
        error: _redactUrlsIn(error),
      );
    });
  }

  /// Clears all captured requests.
  void clear() => _entries.clear();

  void _updateEntry(String id, DebugNetworkEntry Function(DebugNetworkEntry entry) update) {
    if (!isCapturing) {
      return;
    }
    _entries.updateLastWhere((DebugNetworkEntry entry) => entry.id == id, update);
  }

  int _retryCountFor(String method, Uri url) {
    for (final DebugNetworkEntry entry in _entries.newestFirst) {
      if (entry.method == method && entry.url == url) {
        return entry.state == DebugNetworkRequestState.failure ? entry.retryCount + 1 : 0;
      }
    }
    return 0;
  }

  static final RegExp _urlInText = RegExp(r'https?://[^\s,)\]}>"]+');

  /// `dart:io` exceptions print the full URL, including its query string.
  String _redactUrlsIn(String text) {
    return text.replaceAllMapped(_urlInText, (Match match) {
      final Uri? url = Uri.tryParse(match[0]!);
      return url == null ? match[0]! : redaction.redactUrl(url).toString();
    });
  }

  String? _preparePayload(String? payload) {
    if (payload == null || payload.length <= _maxPayloadLength) {
      return redaction.redactBody(payload);
    }
    final String head = payload.substring(0, _maxPayloadLength);
    return '${redaction.redactBody(head)}\n...[truncated]';
  }
}

const Object _sentinel = Object();
