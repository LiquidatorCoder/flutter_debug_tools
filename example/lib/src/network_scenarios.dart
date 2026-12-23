import 'dart:convert';

import 'package:http/http.dart' as http;

/// One request pattern that is interesting to look at in the inspector.
class NetworkScenario {
  const NetworkScenario({required this.title, required this.description, required this.run});

  final String title;
  final String description;

  /// Runs the scenario and returns a short result.
  final Future<String> Function(http.Client client) run;
}

const String _api = 'https://jsonplaceholder.typicode.com';
const Map<String, String> _json = <String, String>{
  'Content-Type': 'application/json; charset=utf-8',
};

final List<NetworkScenario> networkScenarios = <NetworkScenario>[
  NetworkScenario(
    title: 'Load a post',
    description: 'GET with a small JSON response',
    run: (http.Client client) async => _status(await client.get(Uri.parse('$_api/posts/1'))),
  ),
  NetworkScenario(
    title: 'Create a post',
    description: 'POST with a JSON body',
    run: (http.Client client) async => _status(
      await client.post(
        Uri.parse('$_api/posts'),
        headers: _json,
        body: jsonEncode(<String, Object>{'title': 'Hello', 'body': 'From FlutterLens'}),
      ),
    ),
  ),
  NetworkScenario(
    title: 'Sign in',
    description: 'Password and tokens show up as REDACTED',
    run: (http.Client client) async => _status(
      await client.post(
        Uri.parse('$_api/posts?api_key=demo-key'),
        headers: <String, String>{..._json, 'Authorization': 'Bearer demo-token'},
        body: jsonEncode(<String, String>{'user': 'demo', 'password': 'not-a-real-password'}),
      ),
    ),
  ),
  NetworkScenario(
    title: 'Missing page',
    description: 'GET that returns 404',
    run: (http.Client client) async => _status(await client.get(Uri.parse('$_api/posts/999999'))),
  ),
  NetworkScenario(
    title: 'Retry a broken server',
    description: 'Three attempts that all return 503',
    run: (http.Client client) async {
      late http.Response response;
      for (int attempt = 0; attempt < 3; attempt++) {
        response = await client.get(Uri.parse('https://postman-echo.com/status/503'));
        if (response.statusCode < 500) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      return _status(response);
    },
  ),
  NetworkScenario(
    title: 'Unknown host',
    description: 'Fails before a connection is made',
    run: (http.Client client) async =>
        _status(await client.get(Uri.parse('https://no-such-host.invalid/'))),
  ),
  NetworkScenario(
    title: 'Six at once',
    description: 'Parallel requests with different timings',
    run: (http.Client client) async {
      final List<http.Response> responses = await Future.wait(<Future<http.Response>>[
        for (int id = 1; id <= 6; id++) client.get(Uri.parse('$_api/users/$id')),
      ]);
      return '${responses.length} responses';
    },
  ),
  NetworkScenario(
    title: 'Large response',
    description: '150 KB of JSON, clipped in the inspector',
    run: (http.Client client) async => _status(await client.get(Uri.parse('$_api/comments'))),
  ),
];

String _status(http.Response response) => 'HTTP ${response.statusCode}';
