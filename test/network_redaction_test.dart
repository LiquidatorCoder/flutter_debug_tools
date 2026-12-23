import 'package:flutter_debug_tools/flutter_debug_tools.dart';
import 'package:flutter_debug_tools/src/utils/network_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const DebugNetworkRedaction redaction = DebugNetworkRedaction();

  test('hides sensitive headers in any case and keeps the auth scheme', () {
    expect(
      redaction.redactHeaders(<String, String>{
        'Authorization': 'Bearer abc.def',
        'COOKIE': 'session=1',
        'X-Api-Key': 'k',
        'Accept': 'application/json',
      }),
      <String, String>{
        'Authorization': 'Bearer REDACTED',
        'COOKIE': 'REDACTED',
        'X-Api-Key': 'REDACTED',
        'Accept': 'application/json',
      },
    );
  });

  test('an authorization header without a known scheme is hidden completely', () {
    expect(
      redaction.redactHeaders(<String, String>{'authorization': 'raw-token'})['authorization'],
      'REDACTED',
    );
  });

  test('hides credentials and query secrets in URLs', () {
    final String url = redaction
        .redactUrl(Uri.parse('https://me:pw@host.dev/a?api_key=1&page=2&Access-Token=3'))
        .toString();
    expect(url, 'https://REDACTED@host.dev/a?api_key=REDACTED&page=2&Access-Token=REDACTED');
  });

  test('hides JSON fields, also nested, numeric and cut off', () {
    expect(
      redaction.redactBody(r'{"user":{"password":"a\"b","pin": 1234},"name":"Ada"}'),
      '{"user":{"password":"REDACTED","pin": "REDACTED"},"name":"Ada"}',
    );
    expect(redaction.redactBody('{"token":"abc'), '{"token":"REDACTED"');
  });

  test('hides form and multipart fields', () {
    expect(redaction.redactBody('user=ada&password=x%26y'), 'user=ada&password=REDACTED');
    expect(
      redaction.redactBody(
        '--b\r\ncontent-disposition: form-data; name="password"\r\n\r\nhunter2\r\n--b--',
      ),
      isNot(contains('hunter2')),
    );
  });

  test('leaves plain text alone', () {
    expect(redaction.redactBody('a = b, token = c'), 'a = b, token = c');
    expect(redaction.redactBody('<p class="token">x</p>'), '<p class="token">x</p>');
  });

  test('none shows everything', () {
    const DebugNetworkRedaction none = DebugNetworkRedaction.none;
    final Uri url = Uri.parse('https://a:b@c.dev/?token=1');
    expect(none.redactUrl(url), url);
    expect(none.redactBody('{"token":"1"}'), '{"token":"1"}');
    expect(none.redactHeaders(<String, String>{'cookie': '1'})['cookie'], '1');
  });

  group('DebugNetworkStore', () {
    final DebugNetworkStore store = DebugNetworkStore.instance;
    setUp(
      () => store
        ..isCapturing = true
        ..clear(),
    );

    String start([String url = 'https://a.dev/x']) => store.startRequest(
      method: 'get',
      url: Uri.parse(url),
      requestHeaders: const <String, String>{'authorization': 'Bearer t'},
    );

    test('never stores a secret', () {
      final String id = start('https://a.dev/x?token=abc');
      store.failRequest(id: id, error: 'Timeout, uri=https://a.dev/x?token=abc');
      final DebugNetworkEntry entry = store.entries.value.single;
      expect(describeRequest(entry), isNot(contains('abc')));
      expect(entry.requestHeaders['authorization'], 'Bearer REDACTED');
    });

    test('counts retries only after a failure', () {
      store.completeRequest(id: start(), statusCode: 503);
      store.completeRequest(id: start(), statusCode: 503);
      store.completeRequest(id: start(), statusCode: 200);
      store.completeRequest(id: start(), statusCode: 200);
      expect(store.entries.value.map((DebugNetworkEntry e) => e.retryCount), <int>[0, 1, 2, 0]);
    });

    test('keeps the newest 200 requests', () {
      for (int i = 0; i < 230; i++) {
        start('https://a.dev/$i');
      }
      expect(store.entries.value, hasLength(200));
      expect(store.entries.value.first.url.path, '/30');
    });
  });

  test('cURL output cannot run shell code from captured data', () {
    final DebugNetworkEntry entry = DebugNetworkEntry(
      id: '1',
      method: 'POST',
      url: Uri.parse('https://a.dev/'),
      startedAt: DateTime(2026),
      state: DebugNetworkRequestState.success,
      requestHeaders: const <String, String>{'content-length': '3', 'x': r'$(rm)'},
      requestBody: r"it's `id`",
    );
    expect(
      curlCommand(entry),
      "curl -X 'POST' 'https://a.dev/' \\\n"
      "  -H 'x: \$(rm)' \\\n"
      "  --data-raw 'it'\\''s `id`'",
    );
  });
}
