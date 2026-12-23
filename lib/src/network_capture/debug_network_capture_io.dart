import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_debug_tools/src/debug_network_store.dart';

const int _maxCaptureBytes = 64 * 1024;

DebugNetworkStore get _store => DebugNetworkStore.instance;

/// Wraps the current [HttpOverrides] so every new [HttpClient] is recorded.
///
/// Safe to call again: it only wraps when something else replaced the override.
void installDebugNetworkCapture() {
  final HttpOverrides? current = HttpOverrides.current;
  if (current is _FlutterLensHttpOverrides) {
    return;
  }
  HttpOverrides.global = _FlutterLensHttpOverrides(current);
}

/// Restores the override that was active before [installDebugNetworkCapture].
///
/// Clients created earlier keep working. They stop recording as soon as
/// [DebugNetworkStore.isCapturing] is false.
void uninstallDebugNetworkCapture() {
  final HttpOverrides? current = HttpOverrides.current;
  if (current is _FlutterLensHttpOverrides) {
    HttpOverrides.global = current._delegate;
  }
}

class _FlutterLensHttpOverrides extends HttpOverrides {
  _FlutterLensHttpOverrides(this._delegate);

  final HttpOverrides? _delegate;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _DebugHttpClient(
      _delegate?.createHttpClient(context) ?? super.createHttpClient(context),
    );
  }

  @override
  String findProxyFromEnvironment(Uri url, Map<String, String>? environment) {
    return _delegate?.findProxyFromEnvironment(url, environment) ??
        super.findProxyFromEnvironment(url, environment);
  }
}

class _DebugHttpClient implements HttpClient {
  _DebugHttpClient(this._inner);

  final HttpClient _inner;

  Future<HttpClientRequest> _record(
    String method,
    Uri url,
    Future<HttpClientRequest> Function() open,
  ) async {
    if (!_store.isCapturing) {
      return open();
    }
    // Recorded before connecting, so DNS and connection failures show up too.
    final String id = _store.startRequest(
      method: method,
      url: url,
      requestHeaders: const <String, String>{},
    );
    try {
      return _DebugHttpClientRequest(inner: await open(), id: id);
    } catch (error) {
      _store.failRequest(id: id, error: error.toString());
      rethrow;
    }
  }

  Future<HttpClientRequest> _recordHost(
    String method,
    String host,
    int port,
    String path,
    Future<HttpClientRequest> Function() open,
  ) {
    // Mirrors how dart:io splits the query and fragment out of [path].
    final int fragmentStart = path.indexOf('#');
    final String withoutFragment = fragmentStart < 0 ? path : path.substring(0, fragmentStart);
    final int queryStart = withoutFragment.indexOf('?');
    final Uri url = Uri(
      scheme: 'http',
      host: host,
      port: port,
      path: queryStart < 0 ? withoutFragment : withoutFragment.substring(0, queryStart),
      query: queryStart < 0 ? null : withoutFragment.substring(queryStart + 1),
    );
    return _record(method, url, open);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      _record(method, url, () => _inner.openUrl(method, url));

  @override
  Future<HttpClientRequest> getUrl(Uri url) => _record('GET', url, () => _inner.getUrl(url));

  @override
  Future<HttpClientRequest> postUrl(Uri url) => _record('POST', url, () => _inner.postUrl(url));

  @override
  Future<HttpClientRequest> putUrl(Uri url) => _record('PUT', url, () => _inner.putUrl(url));

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) =>
      _record('DELETE', url, () => _inner.deleteUrl(url));

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => _record('PATCH', url, () => _inner.patchUrl(url));

  @override
  Future<HttpClientRequest> headUrl(Uri url) => _record('HEAD', url, () => _inner.headUrl(url));

  @override
  Future<HttpClientRequest> open(String method, String host, int port, String path) =>
      _recordHost(method, host, port, path, () => _inner.open(method, host, port, path));

  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      _recordHost('GET', host, port, path, () => _inner.get(host, port, path));

  @override
  Future<HttpClientRequest> post(String host, int port, String path) =>
      _recordHost('POST', host, port, path, () => _inner.post(host, port, path));

  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      _recordHost('PUT', host, port, path, () => _inner.put(host, port, path));

  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      _recordHost('DELETE', host, port, path, () => _inner.delete(host, port, path));

  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      _recordHost('PATCH', host, port, path, () => _inner.patch(host, port, path));

  @override
  Future<HttpClientRequest> head(String host, int port, String path) =>
      _recordHost('HEAD', host, port, path, () => _inner.head(host, port, path));

  @override
  Duration get idleTimeout => _inner.idleTimeout;

  @override
  set idleTimeout(Duration value) => _inner.idleTimeout = value;

  @override
  Duration? get connectionTimeout => _inner.connectionTimeout;

  @override
  set connectionTimeout(Duration? value) => _inner.connectionTimeout = value;

  @override
  int? get maxConnectionsPerHost => _inner.maxConnectionsPerHost;

  @override
  set maxConnectionsPerHost(int? value) => _inner.maxConnectionsPerHost = value;

  @override
  bool get autoUncompress => _inner.autoUncompress;

  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;

  @override
  String? get userAgent => _inner.userAgent;

  @override
  set userAgent(String? value) => _inner.userAgent = value;

  @override
  set authenticate(Future<bool> Function(Uri url, String scheme, String? realm)? f) =>
      _inner.authenticate = f;

  @override
  void addCredentials(Uri url, String realm, HttpClientCredentials credentials) =>
      _inner.addCredentials(url, realm, credentials);

  @override
  set connectionFactory(
    Future<ConnectionTask<Socket>> Function(Uri url, String? proxyHost, int? proxyPort)? f,
  ) => _inner.connectionFactory = f;

  @override
  set findProxy(String Function(Uri url)? f) => _inner.findProxy = f;

  @override
  set authenticateProxy(
    Future<bool> Function(String host, int port, String scheme, String? realm)? f,
  ) => _inner.authenticateProxy = f;

  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) => _inner.addProxyCredentials(host, port, realm, credentials);

  @override
  set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback,
  ) => _inner.badCertificateCallback = callback;

  @override
  set keyLog(void Function(String line)? callback) => _inner.keyLog = callback;

  @override
  void close({bool force = false}) => _inner.close(force: force);

  /// Keeps apps compiling when a later Dart SDK adds members to this interface.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DebugHttpClientRequest implements HttpClientRequest {
  _DebugHttpClientRequest({required HttpClientRequest inner, required this.id}) : _inner = inner;

  final HttpClientRequest _inner;
  final String id;
  final _BodyRecorder _body = _BodyRecorder();
  bool _isFinished = false;

  void _publishRequestDetails() {
    _store.updateRequest(
      id: id,
      requestHeaders: _flattenHeaders(_inner.headers),
      requestBody: _body.describe(_inner.headers.contentType),
    );
  }

  @override
  void add(List<int> data) {
    _body.add(data);
    _inner.add(data);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) => _inner.addError(error, stackTrace);

  @override
  Future<void> flush() => _inner.flush();

  @override
  Future<void> addStream(Stream<List<int>> stream) {
    return _inner.addStream(
      stream.map((List<int> chunk) {
        _body.add(chunk);
        return chunk;
      }),
    );
  }

  @override
  void write(Object? object) {
    _recordText('$object');
    _inner.write(object);
  }

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) {
    write(objects.join(separator));
  }

  @override
  void writeln([Object? object = '']) => write('$object\n');

  @override
  void writeCharCode(int charCode) {
    _recordText(String.fromCharCode(charCode));
    _inner.writeCharCode(charCode);
  }

  void _recordText(String text) {
    try {
      _body.add(encoding.encode(text));
    } catch (_) {
      // The inner request reports text it cannot encode.
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    _publishRequestDetails();
    try {
      final HttpClientResponse response = await _inner.close();
      if (_isFinished) {
        return response;
      }
      _isFinished = true;
      _store.completeRequest(
        id: id,
        statusCode: response.statusCode,
        responseHeaders: _flattenHeaders(response.headers),
      );
      return _DebugHttpClientResponse(inner: response, id: id);
    } catch (error) {
      _fail(error.toString());
      rethrow;
    }
  }

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {
    if (!_isFinished) {
      _publishRequestDetails();
      _fail(exception?.toString() ?? 'Request aborted');
    }
    _inner.abort(exception, stackTrace);
  }

  void _fail(String error) {
    if (_isFinished) {
      return;
    }
    _isFinished = true;
    _store.failRequest(id: id, error: error);
  }

  @override
  Future<HttpClientResponse> get done => _inner.done;

  @override
  String get method => _inner.method;

  @override
  Uri get uri => _inner.uri;

  @override
  HttpHeaders get headers => _inner.headers;

  @override
  List<Cookie> get cookies => _inner.cookies;

  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;

  @override
  Encoding get encoding => _inner.encoding;

  @override
  set encoding(Encoding value) => _inner.encoding = value;

  @override
  bool get followRedirects => _inner.followRedirects;

  @override
  set followRedirects(bool value) => _inner.followRedirects = value;

  @override
  int get maxRedirects => _inner.maxRedirects;

  @override
  set maxRedirects(int value) => _inner.maxRedirects = value;

  @override
  bool get persistentConnection => _inner.persistentConnection;

  @override
  set persistentConnection(bool value) => _inner.persistentConnection = value;

  @override
  int get contentLength => _inner.contentLength;

  @override
  set contentLength(int value) => _inner.contentLength = value;

  @override
  bool get bufferOutput => _inner.bufferOutput;

  @override
  set bufferOutput(bool value) => _inner.bufferOutput = value;

  /// Keeps apps compiling when a later Dart SDK adds members to this interface.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DebugHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  _DebugHttpClientResponse({required HttpClientResponse inner, required this.id}) : _inner = inner;

  final HttpClientResponse _inner;
  final String id;

  /// Recording happens inside the stream and not in the callbacks given to
  /// [listen], because `fold`, `first`, `forEach` and friends replace those
  /// callbacks after subscribing.
  late final Stream<List<int>> _recorded = _recordBody();

  Stream<List<int>> _recordBody() {
    final _BodyRecorder body = _BodyRecorder();
    bool isFinished = false;
    late final StreamController<List<int>> controller;
    late final StreamSubscription<List<int>> subscription;

    void finish({Object? error}) {
      if (isFinished) {
        return;
      }
      isFinished = true;
      final bool isCompressed =
          _inner.compressionState == HttpClientResponseCompressionState.compressed;
      final String? text = body.describe(_inner.headers.contentType, isCompressed: isCompressed);
      if (error == null) {
        _store.completeRequest(id: id, statusCode: _inner.statusCode, responseBody: text);
      } else {
        _store.failRequest(
          id: id,
          error: error.toString(),
          statusCode: _inner.statusCode,
          responseBody: text,
        );
      }
    }

    controller = StreamController<List<int>>(
      sync: true,
      onListen: () {
        subscription = _inner.listen(
          (List<int> chunk) {
            body.add(chunk);
            controller.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            finish(error: error);
            controller.addError(error, stackTrace);
          },
          onDone: () {
            finish();
            controller.close();
          },
        );
      },
      onPause: () => subscription.pause(),
      onResume: () => subscription.resume(),
      onCancel: () {
        finish();
        return subscription.cancel();
      },
    );
    return controller.stream;
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> data)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _recorded.listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }

  @override
  Future<HttpClientResponse> redirect([String? method, Uri? url, bool? followLoops]) =>
      _inner.redirect(method, url, followLoops);

  @override
  Future<Socket> detachSocket() => _inner.detachSocket();

  @override
  X509Certificate? get certificate => _inner.certificate;

  @override
  HttpClientResponseCompressionState get compressionState => _inner.compressionState;

  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;

  @override
  int get contentLength => _inner.contentLength;

  @override
  List<Cookie> get cookies => _inner.cookies;

  @override
  HttpHeaders get headers => _inner.headers;

  @override
  bool get isRedirect => _inner.isRedirect;

  @override
  bool get persistentConnection => _inner.persistentConnection;

  @override
  String get reasonPhrase => _inner.reasonPhrase;

  @override
  List<RedirectInfo> get redirects => _inner.redirects;

  @override
  int get statusCode => _inner.statusCode;

  /// Keeps apps compiling when a later Dart SDK adds members to this interface.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Keeps the first [_maxCaptureBytes] of a body and counts the rest.
class _BodyRecorder {
  final BytesBuilder _bytes = BytesBuilder();
  int _total = 0;

  void add(List<int> chunk) {
    _total += chunk.length;
    final int remaining = _maxCaptureBytes - _bytes.length;
    if (remaining <= 0 || chunk.isEmpty) {
      return;
    }
    _bytes.add(chunk.length <= remaining ? chunk : chunk.sublist(0, remaining));
  }

  String? describe(ContentType? type, {bool isCompressed = false}) {
    if (_total == 0) {
      return null;
    }
    final Uint8List bytes = _bytes.toBytes();
    if (isCompressed) {
      return '[compressed body, $_total bytes]';
    }
    if (!_isText(type, bytes)) {
      return '[${type?.mimeType ?? 'binary'} body, $_total bytes]';
    }
    final String text = type?.charset?.toLowerCase() == 'iso-8859-1'
        ? latin1.decode(bytes)
        : utf8.decode(bytes, allowMalformed: true);
    return _total > bytes.length ? '$text\n...[truncated, $_total bytes in total]' : text;
  }

  static bool _isText(ContentType? type, Uint8List bytes) {
    if (type != null) {
      final String subType = type.subType.toLowerCase();
      if (type.primaryType == 'text' || type.charset != null) {
        return true;
      }
      const List<String> textMarkers = <String>['json', 'xml', 'form', 'javascript', 'graphql'];
      if (type.primaryType != 'image' && textMarkers.any(subType.contains)) {
        return true;
      }
      if (subType != 'octet-stream') {
        return false;
      }
    }
    // Unknown type: a NUL byte near the start means binary.
    return !bytes.take(512).contains(0);
  }
}

Map<String, String> _flattenHeaders(HttpHeaders headers) {
  final Map<String, String> result = <String, String>{};
  headers.forEach((String name, List<String> values) => result[name] = values.join(', '));
  return result;
}
