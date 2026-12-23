import 'dart:convert';
import 'dart:io';

import 'package:flutter_debug_tools/flutter_debug_tools.dart';
import 'package:flutter_debug_tools/src/debug_network_capture.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DebugNetworkStore store = DebugNetworkStore.instance;
  late HttpServer server;
  late HttpClient client;

  DebugNetworkEntry entry() => store.entries.value.single;
  Uri url(String path) => Uri.parse('http://127.0.0.1:${server.port}$path');

  setUp(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final HttpResponse response = request.response;
      switch (request.uri.path) {
        case '/echo':
          response.headers.contentType = ContentType.json;
          response.write(await utf8.decodeStream(request));
        case '/missing':
          response.statusCode = 404;
        case '/binary':
          response.headers.contentType = ContentType.binary;
          response.add(<int>[0, 159, 146, 150]);
        case '/large':
          response.headers.contentType = ContentType.text;
          response.write('a' * 200000);
        case '/cut':
          final Socket socket = await response.detachSocket(writeHeaders: false);
          socket.write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\npartial');
          await socket.flush();
          socket.destroy();
          return;
        default:
          response.headers.contentType = ContentType.text;
          response.write('hello');
      }
      await response.close();
    });
    store
      ..isCapturing = true
      ..clear();
    installDebugNetworkCapture();
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    uninstallDebugNetworkCapture();
    await server.close(force: true);
  });

  test('records method, headers, bodies and status', () async {
    final HttpClientRequest request = await client.postUrl(url('/echo?page=1'));
    request.headers
      ..contentType = ContentType.json
      ..set('authorization', 'Bearer secret');
    request.write('{"name":"Ada","password":"hunter2"}');
    final HttpClientResponse response = await request.close();
    // The app itself still gets the real data.
    expect(await utf8.decodeStream(response), '{"name":"Ada","password":"hunter2"}');

    expect(entry().method, 'POST');
    expect(entry().url.query, 'page=1');
    expect(entry().statusCode, 200);
    expect(entry().state, DebugNetworkRequestState.success);
    expect(entry().requestHeaders['authorization'], 'Bearer REDACTED');
    expect(entry().requestBody, '{"name":"Ada","password":"REDACTED"}');
    expect(entry().responseBody, '{"name":"Ada","password":"REDACTED"}');
    expect(entry().duration, isNotNull);
  });

  test('records the body for every way of reading a stream', () async {
    final List<Future<Object?> Function(HttpClientResponse)> readers =
        <Future<Object?> Function(HttpClientResponse)>[
          (HttpClientResponse r) => r.fold<int>(0, (int n, List<int> c) => n + c.length),
          (HttpClientResponse r) => r.first,
          (HttpClientResponse r) => r.forEach((_) {}),
          (HttpClientResponse r) => r.toList(),
          (HttpClientResponse r) => r.drain<void>(),
        ];
    for (final Future<Object?> Function(HttpClientResponse) read in readers) {
      store.clear();
      await read(await (await client.getUrl(url('/'))).close());
      expect(entry().responseBody, 'hello');
    }
  });

  test('marks HTTP errors as failures', () async {
    await (await (await client.getUrl(url('/missing'))).close()).drain<void>();
    expect(entry().state, DebugNetworkRequestState.failure);
    expect(entry().statusCode, 404);
  });

  test('records connection failures and passes them on', () async {
    final int closedPort = server.port;
    await server.close(force: true);
    await expectLater(
      client.getUrl(Uri.parse('http://127.0.0.1:$closedPort/')),
      throwsA(isA<SocketException>()),
    );
    expect(entry().state, DebugNetworkRequestState.failure);
    expect(entry().error, isNotNull);
  });

  test('records a response that breaks off', () async {
    final HttpClientResponse response = await (await client.getUrl(url('/cut'))).close();
    await expectLater(response.drain<void>(), throwsA(isA<HttpException>()));
    expect(entry().state, DebugNetworkRequestState.failure);
    expect(entry().statusCode, 200);
  });

  test('describes binary data and limits large bodies', () async {
    await (await (await client.getUrl(url('/binary'))).close()).drain<void>();
    expect(entry().responseBody, contains('4 bytes'));
    store.clear();
    final HttpClientResponse response = await (await client.getUrl(url('/large'))).close();
    expect(await response.fold<int>(0, (int n, List<int> c) => n + c.length), 200000);
    expect(entry().responseBody!.length, lessThan(70000));
  });

  test('get(host, port, path) records the query', () async {
    final HttpClientRequest request = await client.get('127.0.0.1', server.port, '/a?b=c#d');
    await (await request.close()).drain<void>();
    expect(entry().url, url('/a?b=c'));
  });

  test('records nothing when capturing is off, also for existing clients', () async {
    store.isCapturing = false;
    await (await (await client.getUrl(url('/'))).close()).drain<void>();
    expect(store.entries.value, isEmpty);
  });

  test('installing twice wraps once, and uninstall restores the original', () {
    final _MyOverrides mine = _MyOverrides();
    HttpOverrides.global = mine;
    installDebugNetworkCapture();
    final HttpOverrides? installed = HttpOverrides.current;
    installDebugNetworkCapture();
    expect(HttpOverrides.current, same(installed));
    uninstallDebugNetworkCapture();
    expect(HttpOverrides.current, same(mine));
  });
}

class _MyOverrides extends HttpOverrides {}
