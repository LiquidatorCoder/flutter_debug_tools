import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/utils/frame_sampler.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Freezes the screen and shows a magnifier that follows the finger.
///
/// Colors are read from the frozen picture, so the picked color is always the
/// one that was on screen, even if the app is animating.
class PixelColorInspector extends StatefulWidget {
  const PixelColorInspector({
    super.key,
    required this.sampler,
    required this.onColorPicked,
    required this.onCancel,
  });

  final FrameSampler sampler;
  final ValueChanged<Color> onColorPicked;
  final VoidCallback onCancel;

  @override
  State<PixelColorInspector> createState() => _PixelColorInspectorState();
}

class _PixelColorInspectorState extends State<PixelColorInspector> {
  static const int _maxAttempts = 30;

  final ValueNotifier<Offset?> _pointer = ValueNotifier<Offset?>(null);
  SampledFrame? _frame;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) => unawaited(_freeze()));
  }

  @override
  void dispose() {
    _pointer.dispose();
    _frame?.dispose();
    super.dispose();
  }

  Future<void> _freeze() async {
    if (!mounted) {
      return;
    }
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    for (int attempt = 0; attempt < _maxAttempts && mounted; attempt++) {
      try {
        final SampledFrame? frame = await widget.sampler.capture(
          pixelRatio: pixelRatio,
          keepImage: true,
        );
        if (!mounted) {
          frame?.dispose();
          return;
        }
        if (frame != null) {
          setState(() => _frame = frame);
          return;
        }
      } catch (_) {
        break;
      }
      // The app was in the middle of a change. Try again after it has painted.
      await SchedulerBinding.instance.endOfFrame;
    }
    if (mounted) {
      LensController.instance.showToast('Could not read the screen');
      widget.onCancel();
    }
  }

  Color _colorAt(SampledFrame frame, Offset position, Size area) {
    return frame.colorAt(
      (position.dx / area.width * frame.width).floor(),
      (position.dy / area.height * frame.height).floor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final SampledFrame? frame = _frame;
    return Semantics(
      label: 'Color picker',
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (frame == null)
            const AbsorbPointer(child: SizedBox.expand())
          else
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final Size area = constraints.biggest;
                return MouseRegion(
                  cursor: SystemMouseCursors.precise,
                  onHover: (PointerHoverEvent event) => _pointer.value = event.localPosition,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (PointerDownEvent event) => _pointer.value = event.localPosition,
                    onPointerMove: (PointerMoveEvent event) => _pointer.value = event.localPosition,
                    onPointerCancel: (_) => _pointer.value = null,
                    onPointerUp: (PointerUpEvent event) =>
                        widget.onColorPicked(_colorAt(frame, event.localPosition, area)),
                    child: CustomPaint(
                      foregroundPainter: _MagnifierPainter(
                        frame: frame,
                        pointer: _pointer,
                        topPadding: MediaQuery.viewPaddingOf(context).top,
                        colorAt: (Offset position) => _colorAt(frame, position, area),
                      ),
                      child: RawImage(image: frame.image, fit: BoxFit.fill),
                    ),
                  ),
                );
              },
            ),
          LensModeBar(
            icon: LensIcons.dropper,
            text: 'Drag to find a color, release to pick it',
            actionLabel: 'Cancel',
            onAction: widget.onCancel,
          ),
        ],
      ),
    );
  }
}

class _MagnifierPainter extends CustomPainter {
  _MagnifierPainter({
    required this.frame,
    required this.pointer,
    required this.colorAt,
    required this.topPadding,
  }) : super(repaint: pointer);

  static const double _radius = 62;
  static const double _distance = 96;

  /// Space needed above the lens for the color code.
  static const double _labelSpace = 46;
  static const int _pixelsAcross = 13;

  final SampledFrame frame;
  final ValueNotifier<Offset?> pointer;
  final Color Function(Offset position) colorAt;
  final double topPadding;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset? position = pointer.value;
    final ui.Image? image = frame.image;
    if (position == null || image == null) {
      return;
    }
    final Color color = colorAt(position);
    // Above the finger. Near the top it moves sideways, because below it would
    // be covered by the hand.
    final double top = topPadding + _labelSpace + _radius;
    final double missing = top - (position.dy - _distance);
    final double sideways = missing <= 0 ? 0 : (missing * 1.6).clamp(0, _distance + 12);
    final double direction = position.dx > size.width / 2 ? -1 : 1;
    final double edge = _radius + 12;
    final double right = size.width - edge < edge ? edge : size.width - edge;
    final Offset center = Offset(
      (position.dx + sideways * direction).clamp(edge, right),
      missing <= 0 ? position.dy - _distance : top,
    );
    final Rect lens = Rect.fromCircle(center: center, radius: _radius);

    // Marks the sampled point, which is away from the lens.
    canvas
      ..drawCircle(position, 9, _stroke(const Color(0xFF000000), width: 3))
      ..drawCircle(position, 9, _stroke(const Color(0xFFFFFFFF)))
      ..drawCircle(
        center,
        _radius + 6,
        Paint()
          ..color = const Color(0x80000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawCircle(center, _radius + 6, Paint()..color = color)
      ..save()
      ..clipPath(Path()..addOval(lens))
      ..drawColor(LensColors.background, BlendMode.src);

    final int pixelX = (position.dx / size.width * image.width).floor();
    final int pixelY = (position.dy / size.height * image.height).floor();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(
        pixelX - (_pixelsAcross - 1) / 2,
        pixelY - (_pixelsAcross - 1) / 2,
        _pixelsAcross.toDouble(),
        _pixelsAcross.toDouble(),
      ),
      lens,
      Paint()..filterQuality = FilterQuality.none,
    );
    canvas.restore();

    const double cell = _radius * 2 / _pixelsAcross;
    final Rect target = Rect.fromCenter(center: center, width: cell, height: cell);
    canvas
      ..drawRect(target.inflate(1.5), _stroke(const Color(0xFF000000)))
      ..drawRect(target, _stroke(const Color(0xFFFFFFFF)))
      ..drawCircle(center, _radius, _stroke(const Color(0xFFFFFFFF), width: 2));

    final TextPainter label = TextPainter(
      text: TextSpan(text: formatLensHex(color), style: LensText.label),
      textDirection: TextDirection.ltr,
    )..layout();
    final Rect chip = Rect.fromCenter(
      center: center.translate(0, -_radius - 26),
      width: label.width + 24,
      height: 28,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(chip, const Radius.circular(14)),
      Paint()..color = LensColors.background,
    );
    label
      ..paint(canvas, chip.center - Offset(label.width / 2, label.height / 2))
      ..dispose();
  }

  static Paint _stroke(Color color, {double width = 1.5}) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
  }

  @override
  bool shouldRepaint(_MagnifierPainter oldDelegate) => oldDelegate.frame != frame;
}
