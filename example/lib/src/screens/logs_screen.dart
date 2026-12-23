import 'dart:async';
import 'dart:convert';

import 'package:example/src/demo_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});

  static const String route = '/logs';

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  Timer? _stream;
  int _count = 0;

  @override
  void dispose() {
    _stream?.cancel();
    super.dispose();
  }

  void _toggleStream() {
    setState(() {
      if (_stream != null) {
        _stream!.cancel();
        _stream = null;
        return;
      }
      _stream = Timer.periodic(const Duration(milliseconds: 400), (_) {
        debugPrint('debug: Sync tick ${++_count}');
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Logs')),
      body: DemoList(
        children: <Widget>[
          const DemoHint(
            'Send a few messages, then open FlutterLens → Logs. The level comes from words such '
            'as "warning:" or "error:". Tap a log to copy it.',
          ),
          _LogButton('Info', () => debugPrint('info: Cart restored with 3 items')),
          _LogButton('Warning', () => debugPrint('warning: Image cache is 92% full')),
          _LogButton('Error', () => debugPrint('error: Could not save draft')),
          _LogButton(
            'Long JSON',
            () => debugPrint(
              'debug: Response ${const JsonEncoder.withIndent('  ').convert(<String, Object>{
                'order': 'A-1042',
                'items': <Object>[
                  for (int i = 1; i <= 6; i++) <String, Object>{'id': i, 'quantity': i * 2},
                ],
              })}',
            ),
          ),
          _LogButton(
            'Explicit level',
            () => DebugLogStore.instance.add(
              'Added directly to the store',
              level: DebugLogLevel.warning,
            ),
          ),
          _LogButton(
            'Uncaught async error',
            () => unawaited(
              Future<void>.delayed(
                const Duration(milliseconds: 100),
                () => throw StateError('Payment provider returned no session'),
              ),
            ),
          ),
          _LogButton(_stream == null ? 'Start a stream of logs' : 'Stop the stream', _toggleStream),
        ],
      ),
    );
  }
}

class _LogButton extends StatelessWidget {
  const _LogButton(this.label, this.onPressed);

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FilledButton.tonal(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}
