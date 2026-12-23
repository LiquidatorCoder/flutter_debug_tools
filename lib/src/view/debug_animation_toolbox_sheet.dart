import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Speed, pause, curve and highlight controls for the app's animations.
class DebugAnimationToolboxPage extends StatelessWidget {
  const DebugAnimationToolboxPage({super.key, required this.state, required this.onClose});

  final DebugToolsState state;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final LensController controller = LensController.instance;
    final AnimationSettings settings = state.animation;
    void change(AnimationSettings next) => controller.setAnimation(next);

    return LensPageScaffold(
      title: 'Animation',
      onClose: onClose,
      actions: <Widget>[
        if (settings != const AnimationSettings()) ...<Widget>[
          LensTextButton(label: 'Reset', onTap: controller.resetAnimation),
          const SizedBox(width: 4),
        ],
      ],
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.viewPaddingOf(context).bottom),
        children: <Widget>[
          LensCard(
            title: 'Playback',
            child: Column(
              children: <Widget>[
                _SliderRow(
                  title: 'Speed',
                  description: 'Slows down or speeds up every animation in the app.',
                  format: (double value) => '${value.toStringAsFixed(2)}×',
                  value: settings.speed,
                  min: AnimationSettings.minSpeed,
                  max: AnimationSettings.maxSpeed,
                  step: 0.05,
                  onChanged: (double value) => change(settings.copyWith(speed: value)),
                  presets: const <(String, double)>[
                    ('¼×', 0.25),
                    ('½×', 0.5),
                    ('1×', 1),
                    ('2×', 2),
                  ],
                ),
                const LensDivider(),
                _SwitchRow(
                  title: 'Pause animations',
                  description: 'Freezes running animations in place.',
                  value: settings.isPaused,
                  onChanged: (bool value) => change(settings.copyWith(isPaused: value)),
                ),
                const LensDivider(),
                _SwitchRow(
                  title: 'Reduce motion',
                  description: 'Previews the app with the accessibility setting on.',
                  value: settings.isReduced,
                  onChanged: (bool value) => change(settings.copyWith(isReduced: value)),
                ),
              ],
            ),
          ),
          LensCard(
            title: 'Performance',
            child: Column(
              children: <Widget>[
                _SwitchRow(
                  title: 'Frame timing',
                  description: 'Shows FPS and a graph of recent frames.',
                  value: settings.showFrameTiming,
                  onChanged: (bool value) => change(settings.copyWith(showFrameTiming: value)),
                ),
                const LensDivider(),
                _SwitchRow(
                  title: 'Highlight motion',
                  description: 'Glows where the screen is changing.',
                  value: settings.showHighlights,
                  onChanged: (bool value) => unawaited(controller.setHighlights(value)),
                ),
                AnimatedSize(
                  duration: LensMotion.isReduced(context) ? Duration.zero : LensMotion.enter,
                  curve: LensMotion.easeOut,
                  alignment: Alignment.topCenter,
                  child: settings.showHighlights
                      ? _HighlightControls(state: state, onChanged: change)
                      : const SizedBox(width: double.infinity),
                ),
                const LensDivider(),
                const _SchedulerStatus(),
              ],
            ),
          ),
          LensCard(
            title: 'Curve override',
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Applies to animations that read FlutterLensAnimationCurveScope.',
                  style: LensText.caption,
                ),
                const SizedBox(height: 12),
                _CurveGrid(
                  selected: settings.curve,
                  onChanged: (AnimationCurvePreset curve) =>
                      change(settings.copyWith(curve: curve)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightControls extends StatelessWidget {
  const _HighlightControls({required this.state, required this.onChanged});

  final DebugToolsState state;
  final ValueChanged<AnimationSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final AnimationSettings settings = state.animation;
    final String? reason = state.highlightFallbackReason;
    return Column(
      children: <Widget>[
        if (reason != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: LensColors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(LensIcons.warning, size: 16, color: LensColors.orange),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(reason, style: LensText.caption.copyWith(color: LensColors.text)),
                  ),
                ],
              ),
            ),
          )
        else ...<Widget>[
          _SliderRow(
            title: 'Change threshold',
            description: 'How much a pixel must change. Lower finds subtler motion.',
            format: (double value) => value.toStringAsFixed(0),
            value: settings.highlightSensitivity,
            min: AnimationSettings.minSensitivity,
            max: AnimationSettings.maxSensitivity,
            step: 1,
            onChanged: (double value) => onChanged(settings.copyWith(highlightSensitivity: value)),
          ),
          _SliderRow(
            title: 'Sample interval',
            description: 'Lower reacts faster and costs more.',
            format: (double value) => '${value.round()} ms',
            value: settings.highlightIntervalMs.toDouble(),
            min: AnimationSettings.minIntervalMs.toDouble(),
            max: AnimationSettings.maxIntervalMs.toDouble(),
            step: 10,
            onChanged: (double value) =>
                onChanged(settings.copyWith(highlightIntervalMs: value.round())),
          ),
          _SliderRow(
            title: 'Trail length',
            description: 'How long a region keeps glowing.',
            format: (double value) => '${value.round()} ms',
            value: settings.highlightDecayMs.toDouble(),
            min: AnimationSettings.minDecayMs.toDouble(),
            max: AnimationSettings.maxDecayMs.toDouble(),
            step: 30,
            onChanged: (double value) =>
                onChanged(settings.copyWith(highlightDecayMs: value.round())),
          ),
        ],
        _SliderRow(
          title: 'Opacity',
          description: 'Strength of the glow over your UI.',
          format: (double value) => '${(value * 100).round()}%',
          value: settings.highlightOpacity,
          min: AnimationSettings.minOpacity,
          max: AnimationSettings.maxOpacity,
          step: 0.05,
          onChanged: (double value) => onChanged(settings.copyWith(highlightOpacity: value)),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return LensPressable(
      label: '$title. $description',
      isToggled: value,
      pressedScale: 1,
      focusRadius: 0,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _RowText(title: title, description: description),
            ),
            const SizedBox(width: 16),
            LensSwitch(value: value),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.title,
    required this.description,
    required this.format,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
    this.presets = const <(String, double)>[],
  });

  final String title;
  final String description;
  final String Function(double value) format;
  final double value;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;
  final List<(String, double)> presets;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _RowText(title: title, description: description),
                ),
                const SizedBox(width: 16),
                Text(format(value), style: LensText.heading),
              ],
            ),
          ),
          LensSlider(
            label: title,
            format: format,
            value: value,
            min: min,
            max: max,
            step: step,
            onChanged: onChanged,
          ),
          if (presets.isNotEmpty)
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final (String label, double preset) in presets)
                  LensChip(
                    label: label,
                    color: preset == 1 ? LensColors.text : LensColors.pink,
                    isSelected: (value - preset).abs() < 0.001,
                    onTap: () => onChanged(preset),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _RowText extends StatelessWidget {
  const _RowText({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: LensText.heading.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(description, style: LensText.caption),
      ],
    );
  }
}

/// Says whether the app keeps asking for frames.
class _SchedulerStatus extends StatefulWidget {
  const _SchedulerStatus();

  @override
  State<_SchedulerStatus> createState() => _SchedulerStatusState();
}

class _SchedulerStatusState extends State<_SchedulerStatus> {
  Timer? _timer;
  int _activeTickers = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _refresh() {
    final int count = SchedulerBinding.instance.transientCallbackCount;
    if (count != _activeTickers) {
      setState(() => _activeTickers = count);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isActive = _activeTickers > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _RowText(
              title: isActive ? 'Animations are running' : 'No animation is running',
              description: isActive
                  ? 'Something requests a new frame on every refresh.'
                  : 'The app only draws when something changes.',
            ),
          ),
          const SizedBox(width: 16),
          Text(
            '$_activeTickers',
            style: LensText.heading.copyWith(
              color: isActive ? LensColors.green : LensColors.textFaint,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurveGrid extends StatelessWidget {
  const _CurveGrid({required this.selected, required this.onChanged});

  final AnimationCurvePreset selected;
  final ValueChanged<AnimationCurvePreset> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 8;
        final int columns = (constraints.maxWidth / 100).floor().clamp(2, 6);
        final double width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (final AnimationCurvePreset preset in AnimationCurvePreset.values)
              SizedBox(
                width: width.floorToDouble(),
                child: _CurveTile(
                  preset: preset,
                  isSelected: preset == selected,
                  onTap: () => onChanged(preset),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Draws a curve and runs a dot along it once when it is chosen.
///
/// The previews do not loop: that would keep the app animating and hide whether
/// the app itself is idle.
class _CurveTile extends StatefulWidget {
  const _CurveTile({required this.preset, required this.isSelected, required this.onTap});

  final AnimationCurvePreset preset;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_CurveTile> createState() => _CurveTileState();
}

class _CurveTileState extends State<_CurveTile> with SingleTickerProviderStateMixin {
  late final AnimationController _preview = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  void _onTap() {
    widget.onTap();
    if (!LensMotion.isReduced(context)) {
      _preview.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isSelected = widget.isSelected;
    // Pink means "changed", which the default is not.
    final Color accent = widget.preset.curve == null ? LensColors.text : LensColors.pink;
    return LensPressable(
      label: '${widget.preset.label} curve',
      isSelected: isSelected,
      focusRadius: 14,
      onTap: _onTap,
      child: AnimatedContainer(
        duration: LensMotion.quick,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
        decoration: BoxDecoration(
          color: isSelected ? accent.withValues(alpha: 0.12) : LensColors.fill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? accent.withValues(alpha: 0.6) : LensColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 44,
              child: CustomPaint(
                painter: _CurvePainter(
                  curve: widget.preset.curve,
                  progress: _preview,
                  color: isSelected ? accent : LensColors.textFaint,
                ),
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                widget.preset.label,
                style: LensText.caption.copyWith(
                  color: isSelected ? LensColors.text : LensColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({required this.curve, required this.progress, required this.color})
    : super(repaint: progress);

  /// Null draws a dashed line: every animation keeps its own curve.
  final Curve? curve;
  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Leaves room for curves that overshoot 0 to 1.
    final Rect plot = Rect.fromLTRB(4, size.height * 0.2, size.width - 4, size.height - 5);
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final Curve? curve = this.curve;
    if (curve == null) {
      const int dashes = 6;
      for (int i = 0; i < dashes; i++) {
        canvas.drawLine(
          Offset.lerp(plot.bottomLeft, plot.topRight, i / dashes)!,
          Offset.lerp(plot.bottomLeft, plot.topRight, (i + 0.5) / dashes)!,
          stroke,
        );
      }
      return;
    }

    Offset point(double t) =>
        Offset(plot.left + t * plot.width, plot.bottom - curve.transform(t) * plot.height);

    final Path path = Path()..moveTo(plot.left, plot.bottom);
    final int steps = math.max(24, plot.width ~/ 2);
    for (int i = 1; i <= steps; i++) {
      final Offset next = point(i / steps);
      path.lineTo(next.dx, next.dy);
    }
    canvas.drawPath(path, stroke);
    if (progress.value < 1) {
      canvas.drawCircle(point(progress.value), 4.5, Paint()..color = LensColors.text);
    }
  }

  @override
  bool shouldRepaint(_CurvePainter oldDelegate) =>
      oldDelegate.curve != curve || oldDelegate.color != color;
}
