import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Edge tray that opens the tools. Drag it along an edge or to the other side.
class DebugIndicator extends StatefulWidget {
  const DebugIndicator({
    super.key,
    required this.isVisible,
    required this.hasActiveTools,
    required this.onOpen,
  });

  final bool isVisible;

  /// Shows a dot, so a forgotten slow-motion setting is not mistaken for a bug.
  final bool hasActiveTools;
  final VoidCallback onOpen;

  @override
  State<DebugIndicator> createState() => _DebugIndicatorState();
}

class _DebugIndicatorState extends State<DebugIndicator> with SingleTickerProviderStateMixin {
  static const double _touchSize = 48;
  static const double _iconSize = 34;
  static const double _margin = 12;

  /// Moves the tray from [_from] to its resting place after a drag.
  late final AnimationController _settle = AnimationController.unbounded(vsync: this, value: 1);

  /// Top-left corner while dragging or settling, null when docked.
  Offset? _dragPosition;
  Offset _from = Offset.zero;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _settle.addStatusListener((AnimationStatus status) {
      if (status.isCompleted && mounted) {
        setState(() => _dragPosition = null);
      }
    });
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  Offset _dockedPosition(Size area) {
    final ({bool isLeft, double fraction}) dock = LensController.instance.trayPosition;
    final double range = _verticalRange(area);
    return Offset(dock.isLeft ? 0 : area.width - _touchSize, _margin + dock.fraction * range);
  }

  double _verticalRange(Size area) =>
      (area.height - _touchSize - _margin * 2).clamp(0.0, double.infinity);

  Offset _currentPosition(Size area) {
    final Offset? drag = _dragPosition;
    final Offset docked = _dockedPosition(area);
    if (drag == null) {
      return docked;
    }
    if (!_settle.isAnimating) {
      return drag;
    }
    return Offset(
      lerpDouble(_from.dx, docked.dx, _settle.value)!,
      lerpDouble(_from.dy, docked.dy, _settle.value)!,
    );
  }

  void _onPanUpdate(DragUpdateDetails details, Size area) {
    final Offset next = _currentPosition(area) + details.delta;
    _settle.stop();
    setState(() {
      _dragPosition = Offset(
        next.dx.clamp(0.0, area.width - _touchSize),
        next.dy.clamp(_margin, _margin + _verticalRange(area)),
      );
    });
  }

  void _onPanEnd(DragEndDetails details, Size area) {
    final Offset position = _dragPosition ?? _dockedPosition(area);
    final Offset velocity = details.velocity.pixelsPerSecond;
    // Aim for where the throw would land, not for where the finger let go.
    final double landingX = position.dx + _touchSize / 2 + velocity.dx * 0.15;
    final double landingY = position.dy + velocity.dy * 0.12;
    final double range = _verticalRange(area);
    LensController.instance.setTrayPosition(
      isLeft: landingX < area.width / 2,
      fraction: range == 0 ? 0 : ((landingY - _margin) / range).clamp(0.0, 1.0),
    );
    setState(() {
      _isPressed = false;
      _from = position;
      _dragPosition = position;
    });
    if (LensMotion.isReduced(context)) {
      setState(() => _dragPosition = null);
      return;
    }
    _settle.animateWith(SpringSimulation(LensMotion.spring, 0, 1, 0, snapToEnd: true));
  }

  @override
  Widget build(BuildContext context) {
    // In landscape a notch can sit in the middle of the side. In portrait, side
    // insets come from a status area at the top, so the tray can use the edge.
    final bool isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    return SafeArea(
      left: isLandscape,
      right: isLandscape,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size area = constraints.biggest;
          return AnimatedBuilder(
            animation: _settle,
            builder: (BuildContext context, Widget? child) {
              final Offset position = _currentPosition(area);
              return Stack(
                children: <Widget>[
                  Positioned(left: position.dx, top: position.dy, child: _buildTray(area)),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTray(Size area) {
    final bool isLeft = _dragPosition == null
        ? LensController.instance.trayPosition.isLeft
        : _dragPosition!.dx < area.width / 2;
    final bool isReduced = LensMotion.isReduced(context);
    final double hiddenShift = widget.isVisible || isReduced ? 0 : (isLeft ? -1 : 1);

    return IgnorePointer(
      ignoring: !widget.isVisible,
      child: AnimatedSlide(
        offset: Offset(hiddenShift.toDouble(), 0),
        duration: widget.isVisible ? LensMotion.enter : LensMotion.exit,
        curve: LensMotion.easeOut,
        child: AnimatedOpacity(
          opacity: widget.isVisible ? 1 : 0,
          duration: LensMotion.quick,
          child: Semantics(
            container: true,
            button: true,
            label: 'Open FlutterLens',
            value: widget.hasActiveTools ? 'Tools are active' : null,
            onTap: widget.onOpen,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: widget.onOpen,
              onTapDown: (_) => setState(() => _isPressed = true),
              onTapUp: (_) => setState(() => _isPressed = false),
              onTapCancel: () => setState(() => _isPressed = false),
              onPanUpdate: (DragUpdateDetails details) => _onPanUpdate(details, area),
              onPanEnd: (DragEndDetails details) => _onPanEnd(details, area),
              child: SizedBox.square(
                dimension: _touchSize,
                child: AnimatedAlign(
                  duration: LensMotion.quick,
                  alignment: isLeft ? Alignment.centerLeft : Alignment.centerRight,
                  child: AnimatedScale(
                    scale: _isPressed && !isReduced ? 0.92 : 1,
                    duration: LensMotion.press,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        const LensLogo(size: _iconSize),
                        if (widget.hasActiveTools)
                          Positioned(
                            top: -4,
                            left: isLeft ? null : -4,
                            right: isLeft ? -4 : null,
                            child: Container(
                              width: 13,
                              height: 13,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: LensColors.orange,
                                border: Border.all(color: LensColors.background, width: 2),
                              ),
                            ),
                          ),
                      ],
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

/// FlutterLens icon with a soft glow.
class LensLogo extends StatelessWidget {
  const LensLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final int cacheSize = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return DecoratedBox(
      // A shadow costs far less than the blurred copy of the image it replaces.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: <BoxShadow>[
          BoxShadow(color: LensColors.pink.withValues(alpha: 0.4), blurRadius: size * 0.35),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Image.asset(
          'assets/images/icon.png',
          package: 'flutter_debug_tools',
          width: size,
          height: size,
          cacheWidth: cacheSize,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
