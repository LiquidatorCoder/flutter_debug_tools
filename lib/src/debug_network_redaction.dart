import 'package:flutter/foundation.dart';

/// Decides which secrets are hidden before a request reaches the inspector.
///
/// Values are replaced when a request is captured, so secrets are never kept in
/// memory, shown on screen, or copied to the clipboard. Header names, query
/// parameters and body fields are matched without regard to case, `-` or `_`.
///
/// Body redaction is best effort. It covers JSON, form and multipart fields.
///
/// ```dart
/// DebugNetworkStore.instance.redaction = const DebugNetworkRedaction(
///   headers: {...DebugNetworkRedaction.defaultHeaders, 'x-session'},
/// );
/// ```
@immutable
class DebugNetworkRedaction {
  /// Creates a redaction policy.
  const DebugNetworkRedaction({
    this.headers = defaultHeaders,
    this.queryParameters = defaultFields,
    this.bodyFields = defaultFields,
  });

  /// Shows every value as it was sent. Use it only on a device you trust.
  static const DebugNetworkRedaction none = DebugNetworkRedaction(
    headers: <String>{},
    queryParameters: <String>{},
    bodyFields: <String>{},
  );

  /// Header names hidden by default.
  static const Set<String> defaultHeaders = <String>{
    'authorization',
    'proxy-authorization',
    'cookie',
    'set-cookie',
    'x-api-key',
    'api-key',
    'apikey',
    'x-auth-token',
    'x-access-token',
    'x-csrf-token',
    'x-xsrf-token',
    'x-amz-security-token',
    'x-goog-api-key',
  };

  /// Query parameters and body fields hidden by default.
  static const Set<String> defaultFields = <String>{
    'password',
    'passwd',
    'pwd',
    'passcode',
    'secret',
    'client_secret',
    'token',
    'access_token',
    'refresh_token',
    'id_token',
    'auth_token',
    'api_key',
    'private_key',
    'authorization',
    'signature',
    'sig',
    'x-amz-signature',
    'x-amz-credential',
    'x-amz-security-token',
    'x-goog-signature',
    'x-goog-credential',
    'otp',
    'pin',
    'cvv',
    'cvc',
    'card_number',
  };

  /// Text that replaces a hidden value.
  static const String placeholder = 'REDACTED';

  /// Header names whose values are hidden.
  final Set<String> headers;

  /// URL query parameters whose values are hidden.
  final Set<String> queryParameters;

  /// Body fields whose values are hidden.
  final Set<String> bodyFields;

  static final Expando<Set<String>> _normalizedSets = Expando<Set<String>>();

  static bool _contains(Set<String> names, String name) {
    if (names.isEmpty) {
      return false;
    }
    final Set<String> normalized = _normalizedSets[names] ??= names.map(_normalize).toSet();
    return normalized.contains(_normalize(name));
  }

  static String _normalize(String name) => name.toLowerCase().replaceAll(RegExp('[-_]'), '');

  /// Returns [values] with sensitive headers hidden.
  ///
  /// The scheme of an authorization header (`Bearer`, `Basic`) stays readable.
  Map<String, String> redactHeaders(Map<String, String> values) {
    return <String, String>{
      for (final MapEntry<String, String> entry in values.entries)
        entry.key: _contains(headers, entry.key)
            ? _redactHeaderValue(entry.key, entry.value)
            : entry.value,
    };
  }

  static final RegExp _authScheme = RegExp(r'^(Bearer|Basic|Digest|Token|AWS4-HMAC-SHA256)\s+\S');

  static String _redactHeaderValue(String name, String value) {
    final String? scheme = name.toLowerCase().endsWith('authorization')
        ? _authScheme.firstMatch(value)?.group(1)
        : null;
    return scheme == null ? placeholder : '$scheme $placeholder';
  }

  /// Returns [url] with credentials and sensitive query parameters hidden.
  Uri redactUrl(Uri url) {
    if (identical(this, none)) {
      return url;
    }
    Uri result = url;
    if (url.userInfo.isNotEmpty) {
      result = result.replace(userInfo: placeholder);
    }
    if (url.hasQuery) {
      final String query = _redactPairs(url.query, queryParameters);
      if (query != url.query) {
        result = result.replace(query: query);
      }
    }
    return result;
  }

  static final RegExp _jsonField = RegExp(
    r'"([^"\\]{1,64})"(\s*:\s*)("(?:\\.|[^"\\])*(?:"|$)|[^\s,}\]\[{"]+)',
  );
  static final RegExp _multipartField = RegExp(
    r'(name="([^"\r\n]{1,64})"[^\r\n]*\r?\n(?:[^\r\n]+\r?\n)*\r?\n)([^\r\n]*)',
  );

  /// Returns [body] with sensitive fields hidden.
  String? redactBody(String? body) {
    if (body == null || body.isEmpty || bodyFields.isEmpty) {
      return body;
    }
    final String start = body.trimLeft();
    if (start.startsWith('{') || start.startsWith('[')) {
      return body.replaceAllMapped(_jsonField, (Match match) {
        return _contains(bodyFields, match[1]!)
            ? '"${match[1]}"${match[2]}"$placeholder"'
            : match[0]!;
      });
    }
    if (start.startsWith('--')) {
      return body.replaceAllMapped(_multipartField, (Match match) {
        return _contains(bodyFields, match[2]!) ? '${match[1]}$placeholder' : match[0]!;
      });
    }
    if (!start.startsWith('<') && start.contains('=') && !start.contains(RegExp(r'\s'))) {
      return _redactPairs(body, bodyFields);
    }
    return body;
  }

  static String _redactPairs(String source, Set<String> names) {
    return source
        .split('&')
        .map((String pair) {
          final int separator = pair.indexOf('=');
          if (separator <= 0) {
            return pair;
          }
          final String rawName = pair.substring(0, separator);
          return _contains(names, _decode(rawName)) ? '$rawName=$placeholder' : pair;
        })
        .join('&');
  }

  static String _decode(String value) {
    try {
      return Uri.decodeQueryComponent(value);
    } catch (_) {
      return value;
    }
  }
}
