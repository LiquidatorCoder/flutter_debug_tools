import 'package:example/src/demo_theme.dart';
import 'package:example/src/screens/layout_screen.dart';
import 'package:example/src/screens/logs_screen.dart';
import 'package:example/src/screens/motion_screen.dart';
import 'package:example/src/screens/network_screen.dart';
import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const String route = '/';

  static const List<_Demo> _demos = <_Demo>[
    _Demo(
      title: 'Logs',
      description: 'Print messages and throw errors, then search them on the device.',
      icon: Icons.notes_rounded,
      route: LogsScreen.route,
    ),
    _Demo(
      title: 'Network',
      description: 'Send requests that succeed, fail, retry or time out.',
      icon: Icons.wifi_tethering_rounded,
      route: NetworkScreen.route,
    ),
    _Demo(
      title: 'Layout and color',
      description: 'Measure spacing, turn on debug paint and pick exact colors.',
      icon: Icons.straighten_rounded,
      route: LayoutScreen.route,
    ),
    _Demo(
      title: 'Motion',
      description: 'Slow down, pause and swap the curves of live animations.',
      icon: Icons.animation_rounded,
      route: MotionScreen.route,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FlutterLens Example')),
      body: DemoList(
        children: <Widget>[
          const DemoHint(
            'Tap the FlutterLens icon on the edge of the screen to open the tools. '
            'Drag it anywhere if it is in the way.',
          ),
          for (final _Demo demo in _demos)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DemoCard(demo: demo),
            ),
        ],
      ),
    );
  }
}

class _Demo {
  const _Demo({
    required this.title,
    required this.description,
    required this.icon,
    required this.route,
  });

  final String title;
  final String description;
  final IconData icon;
  final String route;
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.demo});

  final _Demo demo;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => Navigator.of(context).pushNamed(demo.route),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(demo.icon, color: theme.colorScheme.onPrimaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        demo.title,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        demo.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
