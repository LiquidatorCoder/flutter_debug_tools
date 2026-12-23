import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Provides what the FlutterLens UI needs from an app shell.
///
/// FlutterLens sits above `MaterialApp`, so there is no overlay, localization,
/// text shortcut or default text style to inherit.
class LensEnvironment extends StatelessWidget {
  const LensEnvironment({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Localizations(
      locale: const Locale('en', 'US'),
      delegates: const <LocalizationsDelegate<dynamic>>[DefaultWidgetsLocalizations.delegate],
      child: MediaQuery.withClampedTextScaling(
        minScaleFactor: 1,
        maxScaleFactor: 1.4,
        child: Shortcuts(
          shortcuts: WidgetsApp.defaultShortcuts,
          child: DefaultTextEditingShortcuts(
            child: Actions(
              actions: WidgetsApp.defaultActions,
              child: DefaultTextStyle(
                style: LensText.body,
                child: IconTheme(
                  data: const IconThemeData(color: LensColors.text, size: 20),
                  child: TapRegionSurface(child: Overlay.wrap(child: child)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Animates [child] in and out, and removes it once the exit has finished.
class LensPresence extends StatefulWidget {
  const LensPresence({
    super.key,
    required this.isVisible,
    required this.child,
    this.offset = const Offset(0, 24),
    this.scale = 1,
    this.scaleAlignment = Alignment.center,
  });

  final bool isVisible;
  final Widget child;

  /// Distance travelled while entering.
  final Offset offset;

  /// Scale at the start of the entrance.
  final double scale;
  final Alignment scaleAlignment;

  @override
  State<LensPresence> createState() => _LensPresenceState();
}

class _LensPresenceState extends State<LensPresence> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: LensMotion.enter,
    reverseDuration: LensMotion.exit,
    value: widget.isVisible ? 1 : 0,
  );
  late final CurvedAnimation _movement = CurvedAnimation(
    parent: _controller,
    curve: LensMotion.easeOut,
    reverseCurve: Curves.easeInCubic,
  );
  late final CurvedAnimation _opacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.6, curve: Curves.easeOut),
    reverseCurve: Curves.easeIn,
  );

  /// Kept so the content does not change or vanish while it leaves.
  Widget? _lastChild;

  @override
  void initState() {
    super.initState();
    _lastChild = widget.isVisible ? widget.child : null;
    _controller.addStatusListener((AnimationStatus status) {
      if (status.isDismissed && !widget.isVisible) {
        setState(() => _lastChild = null);
      }
    });
  }

  @override
  void didUpdateWidget(LensPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible) {
      _lastChild = widget.child;
    }
    if (oldWidget.isVisible != widget.isVisible) {
      widget.isVisible ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _movement.dispose();
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget? child = _lastChild;
    if (child == null) {
      return const SizedBox.shrink();
    }
    final bool isReduced = LensMotion.isReduced(context);
    return IgnorePointer(
      ignoring: !widget.isVisible,
      child: AnimatedBuilder(
        animation: _controller,
        child: child,
        builder: (BuildContext context, Widget? child) {
          final double t = isReduced ? 1 : _movement.value;
          return FadeTransition(
            opacity: _opacity,
            child: Transform.translate(
              offset: widget.offset * (1 - t),
              child: Transform.scale(
                scale: widget.scale + (1 - widget.scale) * t,
                alignment: widget.scaleAlignment,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Full-screen tool page with a title bar.
class LensPageScaffold extends StatelessWidget {
  const LensPageScaffold({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.actions = const <Widget>[],
  });

  static const double maxContentWidth = 760;

  final String title;
  final VoidCallback onClose;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: BlockSemantics(
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: FocusScope(
            autofocus: true,
            child: ColoredBox(
              color: LensColors.background,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: maxContentWidth),
                      child: Column(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: LensText.title,
                                  ),
                                ),
                                for (final Widget action in actions) action,
                                LensIconButton(
                                  icon: LensIcons.close,
                                  label: 'Close $title',
                                  onTap: onClose,
                                ),
                              ],
                            ),
                          ),
                          Expanded(child: child),
                        ],
                      ),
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

/// Bottom sheet that follows the finger and settles with a spring.
class LensSheet extends StatefulWidget {
  const LensSheet({
    super.key,
    required this.isVisible,
    required this.onClose,
    required this.semanticLabel,
    required this.child,
    this.maxHeightFactor = 0.9,
    this.blurBackdrop = false,
    this.avoidSideInsets = false,
  });

  final bool isVisible;
  final VoidCallback onClose;
  final String semanticLabel;
  final double maxHeightFactor;
  final bool blurBackdrop;

  /// Keeps content of a tall sheet clear of a status area or notch at the side.
  final bool avoidSideInsets;
  final Widget child;

  @override
  State<LensSheet> createState() => _LensSheetState();
}

class _LensSheetState extends State<LensSheet> with SingleTickerProviderStateMixin {
  static const double _maxWidth = 600;
  static const double _flingVelocity = 600;

  final GlobalKey _sheetKey = GlobalKey();

  /// 0 is hidden, 1 is fully open. Linear, so a drag maps 1:1 to the finger.
  late final AnimationController _controller = AnimationController(vsync: this);
  Widget? _lastChild;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((AnimationStatus status) {
      if (!widget.isVisible && !_controller.isAnimating && _controller.value <= 0.001) {
        setState(() => _lastChild = null);
      }
    });
    if (widget.isVisible) {
      _lastChild = widget.child;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isVisible) {
          _settle();
        }
      });
    }
  }

  @override
  void didUpdateWidget(LensSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible) {
      _lastChild = widget.child;
    }
    if (oldWidget.isVisible != widget.isVisible) {
      _settle(velocity: _releaseVelocity);
      _releaseVelocity = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Velocity of the drag that closed the sheet, in sheet heights per second.
  double _releaseVelocity = 0;

  void _settle({double velocity = 0}) {
    final double target = widget.isVisible ? 1 : 0;
    if (LensMotion.isReduced(context)) {
      _controller.animateTo(target, duration: LensMotion.quick);
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        LensMotion.spring,
        _controller.value,
        target,
        velocity,
        tolerance: const Tolerance(distance: 0.0005, velocity: 0.005),
        snapToEnd: true,
      ),
    );
  }

  double get _sheetHeight {
    final Size? size = _sheetKey.currentContext?.size;
    return size == null || size.height <= 0 ? 1 : size.height;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (widget.isVisible) {
      _controller.value -= details.delta.dy / _sheetHeight;
    }
  }

  void _onDragEnd(DragEndDetails details) {
    if (!widget.isVisible) {
      return;
    }
    final double velocity = details.primaryVelocity ?? 0;
    final double relative = -velocity / _sheetHeight;
    if (velocity > _flingVelocity || (velocity > -_flingVelocity && _controller.value < 0.6)) {
      _releaseVelocity = relative;
      widget.onClose();
    } else {
      _settle(velocity: relative);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget? child = _lastChild;
    if (child == null) {
      return const SizedBox.shrink();
    }
    final Size size = MediaQuery.sizeOf(context);
    final bool isReduced = LensMotion.isReduced(context);

    final Widget sheet = GestureDetector(
      excludeFromSemantics: true,
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      child: Container(
        key: _sheetKey,
        width: double.infinity,
        constraints: BoxConstraints(
          maxWidth: _maxWidth,
          maxHeight: size.height * widget.maxHeightFactor,
        ),
        decoration: const BoxDecoration(
          color: LensColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: LensColors.lineStrong)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, -8)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              height: 22,
              child: Center(
                child: SizedBox(
                  width: 36,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: LensColors.lineStrong,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              child: SafeArea(
                top: false,
                bottom: false,
                left: widget.avoidSideInsets && size.width < _maxWidth,
                right: widget.avoidSideInsets && size.width < _maxWidth,
                child: child,
              ),
            ),
          ],
        ),
      ),
    );

    return IgnorePointer(
      ignoring: !widget.isVisible,
      child: BlockSemantics(
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: widget.semanticLabel,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: 'Close ${widget.semanticLabel}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onClose,
                    child: FadeTransition(
                      opacity: _controller,
                      child: widget.blurBackdrop
                          ? ClipRect(
                              child: BackdropFilter(
                                filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                                child: const ColoredBox(color: Color(0x8C0A0A0C)),
                              ),
                            )
                          : const ColoredBox(color: Color(0xA60A0A0C)),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: isReduced
                    ? FadeTransition(opacity: _controller, child: sheet)
                    : SlideTransition(
                        position: _controller.drive(
                          Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero),
                        ),
                        child: sheet,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows [LensController.toast] messages near the bottom of the screen.
class LensToastHost extends StatefulWidget {
  const LensToastHost({super.key});

  @override
  State<LensToastHost> createState() => _LensToastHostState();
}

class _LensToastHostState extends State<LensToastHost> {
  static const Duration _visibleFor = Duration(milliseconds: 1600);

  LensToastMessage? _message;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    LensController.instance.toast.addListener(_onToast);
  }

  @override
  void dispose() {
    LensController.instance.toast.removeListener(_onToast);
    _timer?.cancel();
    super.dispose();
  }

  void _onToast() {
    _timer?.cancel();
    final LensToastMessage? message = LensController.instance.toast.value;
    setState(() => _message = message);
    if (message != null) {
      _timer = Timer(_visibleFor, () => setState(() => _message = null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final LensToastMessage? message = _message;
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
            child: LensPresence(
              isVisible: message != null,
              offset: const Offset(0, 16),
              scale: 0.96,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: LensColors.text,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(LensIcons.check, size: 16, color: LensColors.background),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          message?.text ?? '',
                          style: LensText.label.copyWith(color: LensColors.background),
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
    );
  }
}

/// Bar shown while a tool takes over touch input, with the way out.
class LensModeBar extends StatelessWidget {
  const LensModeBar({
    super.key,
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          constraints: const BoxConstraints(maxWidth: 440),
          decoration: BoxDecoration(
            color: LensColors.background,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: LensColors.lineStrong),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 8)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: LensColors.orange),
              const SizedBox(width: 10),
              Flexible(
                child: Text(text, style: LensText.label.copyWith(color: LensColors.textMuted)),
              ),
              const SizedBox(width: 12),
              LensTextButton(label: actionLabel, onTap: onAction),
            ],
          ),
        ),
      ),
    );
  }
}
