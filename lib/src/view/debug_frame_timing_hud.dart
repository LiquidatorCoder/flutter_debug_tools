import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Small overlay with FPS, frame cost and a graph of recent frames.
class DebugFrameTimingHud extends StatefulWidget {
  const DebugFrameTimingHud({super.key});

  @override
  State<DebugFrameTimingHud> createState() => _DebugFrameTimingHudState();
}

class _DebugFrameTimingHudState extends State<DebugFrameTimingHud> {
  final FrameStats _stats = FrameStats();
  bool _isWaitingForOwnFrame = false;

  Alignment _corner = Alignment.topRight;
  bool _isCompact = false;

  /// Distance dragged from the corner, or null while docked.
  Offset? _drag;

  /// Docks in the corner closest to where the drag was heading.
  void _onPanEnd(DragEndDetails details, Size area, Size card) {
    final Offset velocity = details.velocity.pixelsPerSecond;
    final Offset landing =
        _corner.inscribe(card, Offset.zero & area).center + _drag! + velocity * 0.12;
    setState(() {
      _corner = Alignment(
        landing.dx < area.width / 2 ? -1 : 1,
        landing.dy < area.height / 2 ? -1 : 1,
      );
      _drag = null;
    });
  }

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stats.refreshRate = View.of(context).display.refreshRate;
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    // Updating the HUD draws one frame. Without this check that frame would
    // update the HUD again, and an idle app would never stop rendering.
    if (_isWaitingForOwnFrame && timings.length == 1) {
      _isWaitingForOwnFrame = false;
      return;
    }
    for (final FrameTiming timing in timings) {
      _stats.add(
        vsyncStart: timing.timestampInMicroseconds(FramePhase.vsyncStart) / 1000,
        cost: math.max(
          timing.buildDuration.inMicroseconds / 1000,
          timing.rasterDuration.inMicroseconds / 1000,
        ),
      );
    }
    setState(() => _isWaitingForOwnFrame = true);
  }

  @override
  Widget build(BuildContext context) {
    final bool isJanky = _stats.jankyFrames > 0;
    final Color accent = isJanky ? LensColors.orange : LensColors.green;
    final TextStyle muted = LensText.caption.copyWith(color: LensColors.textMuted);

    final Widget fps = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          _stats.fps == null ? '–' : _stats.fps!.toStringAsFixed(0),
          style: (_isCompact ? LensText.heading : LensText.title).copyWith(color: accent),
        ),
        const SizedBox(width: 4),
        Text('FPS', style: muted),
      ],
    );
    final Widget details = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 144),
      // Grows with large text.
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                fps,
                const SizedBox(width: 12),
                const Spacer(),
                Text(isJanky ? '${_stats.jankyFrames} slow' : 'Smooth', style: muted),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 24,
              child: CustomPaint(
                painter: _FrameGraphPainter(
                  costs: _stats.costs.toList(growable: false),
                  budget: _stats.budgetMs,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Text('Avg ${_stats.averageMs.toStringAsFixed(1)} ms', style: muted),
                const SizedBox(width: 12),
                const Spacer(),
                Text('Max ${_stats.worstMs.toStringAsFixed(1)} ms', style: muted),
              ],
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      minimum: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) => AnimatedAlign(
          alignment: _corner,
          duration: LensMotion.isReduced(context) ? Duration.zero : LensMotion.enter,
          curve: LensMotion.easeOut,
          child: Transform.translate(
            offset: _drag ?? Offset.zero,
            child: Builder(
              builder: (BuildContext cardContext) => Semantics(
                container: true,
                button: true,
                label: 'Frame timing',
                hint: _isCompact ? 'Shows details' : 'Hides details',
                excludeSemantics: true,
                onTap: () => setState(() => _isCompact = !_isCompact),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () => setState(() => _isCompact = !_isCompact),
                  onPanUpdate: (DragUpdateDetails details) =>
                      setState(() => _drag = (_drag ?? Offset.zero) + details.delta),
                  onPanEnd: (DragEndDetails details) =>
                      _onPanEnd(details, constraints.biggest, cardContext.size ?? Size.zero),
                  child: RepaintBoundary(
                    child: Container(
                      padding: _isCompact
                          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
                          : const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: LensColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: LensColors.lineStrong),
                      ),
                      child: _isCompact ? fps : details,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rolling statistics for the most recent frames.
class FrameStats {
  static const int window = 45;

  final ListQueue<double> _costs = ListQueue<double>(window);
  final ListQueue<double> _intervals = ListQueue<double>(window);
  double? _lastVsync;
  double _refreshRate = 60;

  /// Display refresh rate. Unknown or invalid values fall back to 60 Hz.
  double get refreshRate => _refreshRate;
  set refreshRate(double value) => _refreshRate = value.isFinite && value >= 24 ? value : 60;

  /// Time one frame may take on this display.
  double get budgetMs => 1000 / _refreshRate;

  /// Slowest thread's time per frame, oldest first.
  Iterable<double> get costs => _costs;

  double get averageMs =>
      _costs.isEmpty ? 0 : _costs.reduce((double a, double b) => a + b) / _costs.length;

  double get worstMs => _costs.isEmpty ? 0 : _costs.reduce(math.max);

  int get jankyFrames => _costs.where((double cost) => cost > budgetMs).length;

  /// Frames per second while the app is animating, or null before two
  /// consecutive frames were seen.
  double? get fps {
    if (_intervals.isEmpty) {
      return null;
    }
    final double total = _intervals.reduce((double a, double b) => a + b);
    return (1000 * _intervals.length / total).clamp(0, _refreshRate);
  }

  void add({required double vsyncStart, required double cost}) {
    final double? last = _lastVsync;
    _lastVsync = vsyncStart;
    if (last != null) {
      final double interval = vsyncStart - last;
      // A long gap means the app was idle and not that a frame was slow.
      final bool wasIdle = interval > 250 && cost < interval / 2;
      if (interval > 0 && !wasIdle) {
        _push(_intervals, interval);
      }
    }
    _push(_costs, cost);
  }

  static void _push(ListQueue<double> queue, double value) {
    if (queue.length == window) {
      queue.removeFirst();
    }
    queue.addLast(value);
  }
}

class _FrameGraphPainter extends CustomPainter {
  const _FrameGraphPainter({required this.costs, required this.budget});

  final List<double> costs;
  final double budget;

  @override
  void paint(Canvas canvas, Size size) {
    final double slot = size.width / FrameStats.window;
    final double scale = size.height / (budget * 2);
    final Paint paint = Paint();
    for (int i = 0; i < costs.length; i++) {
      final double height = (costs[i] * scale).clamp(1.5, size.height);
      final double right = size.width - (costs.length - 1 - i) * slot;
      paint.color = costs[i] > budget ? LensColors.orange : LensColors.green;
      canvas.drawRect(
        Rect.fromLTRB(right - slot + 1, size.height - height, right, size.height),
        paint,
      );
    }
    // The line marks the budget: bars above it missed a frame.
    canvas.drawRect(
      Rect.fromLTWH(0, size.height / 2, size.width, 1),
      Paint()..color = LensColors.lineStrong,
    );
  }

  @override
  bool shouldRepaint(_FrameGraphPainter oldDelegate) => true;
}
