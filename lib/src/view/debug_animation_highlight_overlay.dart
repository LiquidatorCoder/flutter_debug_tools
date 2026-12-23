import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/utils/frame_sampler.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Motion heatmap: compares low-resolution frames and glows where they differ.
class DebugAnimationHighlightOverlay extends StatefulWidget {
  const DebugAnimationHighlightOverlay({
    super.key,
    required this.sampler,
    required this.settings,
    required this.onUnavailable,
  });

  final FrameSampler sampler;
  final AnimationSettings settings;
  final VoidCallback onUnavailable;

  @override
  State<DebugAnimationHighlightOverlay> createState() => _DebugAnimationHighlightOverlayState();
}

class _DebugAnimationHighlightOverlayState extends State<DebugAnimationHighlightOverlay> {
  /// A quarter of the logical size is enough to find moving regions and reads
  /// 16 times fewer pixels than a full-size capture.
  static const double _pixelRatio = 0.25;

  final MotionHeatmap _heatmap = MotionHeatmap();
  final Stopwatch _sinceSample = Stopwatch()..start();
  Timer? _timer;
  bool _isSampling = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(DebugAnimationHighlightOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.highlightIntervalMs != widget.settings.highlightIntervalMs) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _heatmap.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      Duration(milliseconds: widget.settings.highlightIntervalMs),
      (_) => unawaited(_sample()),
    );
  }

  Future<void> _sample() async {
    if (_isSampling) {
      return;
    }
    _isSampling = true;
    try {
      final SampledFrame? frame = await widget.sampler.capture(pixelRatio: _pixelRatio);
      if (!mounted || frame == null) {
        return;
      }
      final double elapsedMs = _sinceSample.elapsedMicroseconds / 1000;
      _sinceSample.reset();
      _heatmap.add(
        frame,
        threshold: widget.settings.highlightSensitivity,
        decay: elapsedMs / widget.settings.highlightDecayMs,
      );
    } catch (_) {
      _timer?.cancel();
      if (mounted) {
        widget.onUnavailable();
      }
    } finally {
      _isSampling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _HeatmapPainter(_heatmap, opacity: widget.settings.highlightOpacity),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// Turns consecutive frames into a grid of "how much moved here" values.
class MotionHeatmap extends ChangeNotifier {
  static const int _targetColumns = 24;
  static const int _targetRows = 40;

  Uint8List? _previous;
  int _width = 0;
  int _height = 0;

  int columns = 0;
  int rows = 0;

  /// Heat from 0 to 1 per cell, row by row.
  Float32List heat = Float32List(0);

  /// Compares [frame] with the previous one.
  ///
  /// A pixel counts as changed when its channels differ by [threshold] on
  /// average. Existing heat drops by [decay].
  void add(SampledFrame frame, {required double threshold, required double decay}) {
    final Uint8List pixels = frame.pixels;
    final Uint8List? previous = _previous;
    final int width = frame.width;
    final int height = frame.height;
    _previous = pixels;

    if (previous == null || width != _width || height != _height) {
      _width = width;
      _height = height;
      columns = width < _targetColumns ? width : _targetColumns;
      rows = height < _targetRows ? height : _targetRows;
      heat = Float32List(columns * rows);
      notifyListeners();
      return;
    }

    final Int32List changed = Int32List(heat.length);
    final Int32List total = Int32List(heat.length);
    final int channelThreshold = (threshold * 3).round();
    int offset = 0;
    for (int y = 0; y < height; y++) {
      final int rowStart = (y * rows ~/ height) * columns;
      for (int x = 0; x < width; x++, offset += 4) {
        final int cell = rowStart + x * columns ~/ width;
        final int difference =
            (pixels[offset] - previous[offset]).abs() +
            (pixels[offset + 1] - previous[offset + 1]).abs() +
            (pixels[offset + 2] - previous[offset + 2]).abs();
        if (difference >= channelThreshold) {
          changed[cell]++;
        }
        total[cell]++;
      }
    }

    bool hasChanged = false;
    for (int i = 0; i < heat.length; i++) {
      final double activity = total[i] == 0 ? 0 : (changed[i] / total[i] * 5).clamp(0.0, 1.0);
      final double cooled = (heat[i] - decay).clamp(0.0, 1.0);
      final double next = activity > cooled ? activity : cooled;
      if ((next - heat[i]).abs() > 0.01) {
        heat[i] = next;
        hasChanged = true;
      }
    }
    if (hasChanged) {
      notifyListeners();
    }
  }
}

class _HeatmapPainter extends CustomPainter {
  _HeatmapPainter(this.heatmap, {required this.opacity}) : super(repaint: heatmap);

  final MotionHeatmap heatmap;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (heatmap.columns == 0 || heatmap.rows == 0) {
      return;
    }
    final double cellWidth = size.width / heatmap.columns;
    final double cellHeight = size.height / heatmap.rows;
    final Paint paint = Paint();
    for (int i = 0; i < heatmap.heat.length; i++) {
      final double heat = heatmap.heat[i];
      if (heat <= 0.02) {
        continue;
      }
      final Rect cell = Rect.fromLTWH(
        (i % heatmap.columns) * cellWidth,
        (i ~/ heatmap.columns) * cellHeight,
        cellWidth,
        cellHeight,
      );
      paint.color = Color.lerp(
        LensColors.orange,
        LensColors.pink,
        heat,
      )!.withValues(alpha: heat * opacity);
      canvas.drawRRect(RRect.fromRectAndRadius(cell.deflate(0.5), const Radius.circular(3)), paint);
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter oldDelegate) =>
      oldDelegate.heatmap != heatmap || oldDelegate.opacity != opacity;
}

/// Edge glow that follows overall frame activity.
///
/// Used where frames cannot be sampled safely. It only listens to frame timings.
class DebugActivityOverlay extends StatefulWidget {
  const DebugActivityOverlay({super.key, required this.opacity});

  final double opacity;

  @override
  State<DebugActivityOverlay> createState() => _DebugActivityOverlayState();
}

class _DebugActivityOverlayState extends State<DebugActivityOverlay> {
  static const Duration _idleAfter = Duration(milliseconds: 400);

  Timer? _idleTimer;
  bool _isActive = false;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _idleTimer?.cancel();
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    // The glow itself needs a few frames, so a short batch is not activity.
    if (timings.length < 3) {
      return;
    }
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleAfter, () => setState(() => _isActive = false));
    if (!_isActive) {
      setState(() => _isActive = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: _isActive ? widget.opacity : 0,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            border: Border.fromBorderSide(BorderSide(color: LensColors.pink, width: 4)),
          ),
        ),
      ),
    );
  }
}
