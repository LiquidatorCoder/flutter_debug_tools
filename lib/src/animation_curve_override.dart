import 'package:flutter/widgets.dart';

/// Carries the curve chosen in the Animation Toolbox to your animations.
///
/// Flutter has no global hook for curves, so an animation has to opt in with
/// [resolve].
class FlutterLensAnimationCurveScope extends InheritedWidget {
  /// Provides [overrideCurve] to everything below. FlutterLens adds this itself.
  const FlutterLensAnimationCurveScope({super.key, required super.child, this.overrideCurve});

  /// Curve that replaces every opted-in curve, or null for no override.
  final Curve? overrideCurve;

  /// Returns the override if one is active, and [fallback] otherwise.
  ///
  /// Safe to use without FlutterLens in the tree.
  static Curve resolve(BuildContext context, Curve fallback) {
    final FlutterLensAnimationCurveScope? scope = context
        .dependOnInheritedWidgetOfExactType<FlutterLensAnimationCurveScope>();
    return scope?.overrideCurve ?? fallback;
  }

  @override
  bool updateShouldNotify(FlutterLensAnimationCurveScope oldWidget) =>
      oldWidget.overrideCurve != overrideCurve;
}
