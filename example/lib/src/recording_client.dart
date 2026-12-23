import 'package:flutter/foundation.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';
import 'package:http/http.dart' as http;

/// Creates the client used by the demo.
///
/// FlutterLens records `dart:io` traffic by itself, which covers mobile and
/// desktop. Browsers have no such hook, so the web build reports its requests.
http.Client createClient() => kIsWeb ? RecordingClient(http.Client()) : http.Client();

/// Shows how to report requests to FlutterLens by hand.
class RecordingClient extends http.BaseClient {
  RecordingClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final DebugNetworkStore store = DebugNetworkStore.instance;
    final String id = store.startRequest(
      method: request.method,
      url: request.url,
      requestHeaders: request.headers,
      requestBody: request is http.Request && request.body.isNotEmpty ? request.body : null,
    );
    try {
      final http.Response response = await http.Response.fromStream(await _inner.send(request));
      store.completeRequest(
        id: id,
        statusCode: response.statusCode,
        responseHeaders: response.headers,
        responseBody: response.body,
      );
      return http.StreamedResponse(
        Stream<List<int>>.value(response.bodyBytes),
        response.statusCode,
        contentLength: response.bodyBytes.length,
        request: request,
        headers: response.headers,
        reasonPhrase: response.reasonPhrase,
      );
    } catch (error) {
      store.failRequest(id: id, error: '$error');
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
