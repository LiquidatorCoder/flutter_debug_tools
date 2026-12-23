import 'dart:math' as math;

import 'package:example/src/demo_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_debug_tools/flutter_debug_tools.dart';

class MotionScreen extends StatefulWidget {
  const MotionScreen({super.key});

  static const String route = '/motion';

  @override
  State<MotionScreen> createState() => _MotionScreenState();
}

class _MotionScreenState extends State<MotionScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _orbit = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  bool _isMoved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _orbit.stop();
    } else if (!_orbit.isAnimating) {
      _orbit.repeat();
    }
  }

  @override
  void dispose() {
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    // Curves opt in to the override with one call. Without FlutterLens this
    // returns the fallback.
    final Curve curve = FlutterLensAnimationCurveScope.resolve(context, Curves.easeOutCubic);
    return Scaffold(
      appBar: AppBar(title: const Text('Motion')),
      body: DemoList(
        children: <Widget>[
          const DemoHint(
            'Open FlutterLens → Animation. Change the speed, pause, or choose a curve and press '
            'Move. Highlight motion shows where the screen is changing.',
          ),
          const DemoHeading('Follows the curve override'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 700),
                    curve: curve,
                    alignment: _isMoved ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => setState(() => _isMoved = !_isMoved),
                    child: const Text('Move'),
                  ),
                ],
              ),
            ),
          ),
          const DemoHeading('Runs all the time'),
          Card(
            child: SizedBox(
              height: 220,
              child: RepaintBoundary(child: CustomPaint(painter: _OrbitPainter(_orbit, colors))),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.progress, this.colors) : super(repaint: progress);

  final Animation<double> progress;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final Paint ring = Paint()
      ..color = colors.outlineVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (int i = 0; i < 3; i++) {
      final double radius = 32.0 + i * 28;
      final double angle = progress.value * math.pi * 2 * (3 - i) + i * 2;
      canvas
        ..drawCircle(center, radius, ring)
        ..drawCircle(
          center + Offset.fromDirection(angle, radius),
          9,
          Paint()..color = <Color>[colors.primary, colors.tertiary, colors.secondary][i],
        );
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) => oldDelegate.colors != colors;
}
