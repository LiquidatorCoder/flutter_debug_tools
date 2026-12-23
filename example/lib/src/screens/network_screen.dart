import 'package:example/src/demo_theme.dart';
import 'package:example/src/network_scenarios.dart';
import 'package:example/src/recording_client.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class NetworkScreen extends StatefulWidget {
  const NetworkScreen({super.key});

  static const String route = '/network';

  @override
  State<NetworkScreen> createState() => _NetworkScreenState();
}

class _NetworkScreenState extends State<NetworkScreen> {
  final http.Client _client = createClient();
  final Map<NetworkScenario, String> _results = <NetworkScenario, String>{};
  final Set<NetworkScenario> _running = <NetworkScenario>{};

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _run(NetworkScenario scenario) async {
    setState(() => _running.add(scenario));
    String result;
    try {
      result = await scenario.run(_client);
    } catch (_) {
      result = 'Failed';
    }
    if (mounted) {
      setState(() {
        _running.remove(scenario);
        _results[scenario] = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Network')),
      body: DemoList(
        children: <Widget>[
          const DemoHint(
            'Run a request, then open FlutterLens → Network. Open an entry to see headers and '
            'bodies or to copy it as cURL.',
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (final NetworkScenario scenario in networkScenarios)
                  ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    title: Text(
                      scenario.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(scenario.description),
                    trailing: _running.contains(scenario)
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(
                            _results[scenario] ?? 'Run',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                    onTap: _running.contains(scenario) ? null : () => _run(scenario),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
