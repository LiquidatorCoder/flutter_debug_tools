import 'dart:convert';

import 'package:flutter_debug_tools/src/debug_network_store.dart';

/// Indents [body] when it is valid JSON and returns it unchanged otherwise.
String prettyBody(String body) {
  final String trimmed = body.trimLeft();
  if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
    return body;
  }
  try {
    return const JsonEncoder.withIndent('  ').convert(jsonDecode(body));
  } catch (_) {
    return body;
  }
}

/// Builds a `curl` command that repeats [entry].
///
/// Hidden secrets stay hidden, so they have to be filled in by hand.
String curlCommand(DebugNetworkEntry entry) {
  final List<String> parts = <String>[
    'curl -X ${_shellQuote(entry.method)} ${_shellQuote(entry.url.toString())}',
    for (final MapEntry<String, String> header in entry.requestHeaders.entries)
      // curl sets this itself, and a wrong value breaks the request.
      if (header.key.toLowerCase() != 'content-length')
        '-H ${_shellQuote('${header.key}: ${header.value}')}',
    if (entry.requestBody != null) '--data-raw ${_shellQuote(entry.requestBody!)}',
  ];
  return parts.join(' \\\n  ');
}

/// Single quotes stop the shell from expanding anything in captured data.
String _shellQuote(String value) => "'${value.replaceAll("'", r"'\''")}'";

/// Full text report of [entry].
String describeRequest(DebugNetworkEntry entry) {
  String headers(Map<String, String> values) {
    if (values.isEmpty) {
      return '--';
    }
    final List<String> lines = <String>[
      for (final MapEntry<String, String> entry in values.entries) '${entry.key}: ${entry.value}',
    ]..sort();
    return lines.join('\n');
  }

  return <String>[
    '${entry.method} ${entry.url}',
    'State: ${entry.state.name}',
    'Status: ${entry.statusCode ?? '--'}',
    'Started: ${entry.startedAt.toIso8601String()}',
    'Duration: ${entry.duration == null ? '--' : '${entry.duration!.inMilliseconds} ms'}',
    if (entry.retryCount > 0) 'Retries: ${entry.retryCount}',
    if (entry.error != null) 'Error: ${entry.error}',
    '',
    'REQUEST HEADERS',
    headers(entry.requestHeaders),
    '',
    'REQUEST BODY',
    entry.requestBody ?? '--',
    '',
    'RESPONSE HEADERS',
    headers(entry.responseHeaders),
    '',
    'RESPONSE BODY',
    entry.responseBody ?? '--',
  ].join('\n');
}

/// `240 ms` or `1.32 s`.
String formatDuration(Duration? duration) {
  if (duration == null) {
    return 'Pending';
  }
  final int ms = duration.inMilliseconds;
  return ms < 1000 ? '$ms ms' : '${(ms / 1000).toStringAsFixed(2)} s';
}
