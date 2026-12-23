import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// Curves offered by the Animation Toolbox.
enum AnimationCurvePreset {
  system('system', 'App default', null),
  linear('linear', 'Linear', Curves.linear),
  easeIn('easeIn', 'Ease In', Curves.easeIn),
  easeOut('easeOut', 'Ease Out', Curves.easeOut),
  easeInOut('easeInOut', 'Ease In Out', Curves.easeInOut),
  easeInCubic('easeInCubic', 'Ease In Cubic', Curves.easeInCubic),
  easeOutCubic('easeOutCubic', 'Ease Out Cubic', Curves.easeOutCubic),
  easeInOutCubic('easeInOutCubic', 'Ease In Out Cubic', Curves.easeInOutCubic),
  fastOutSlowIn('fastOutSlowIn', 'Fast Out Slow In', Curves.fastOutSlowIn),
  decelerate('decelerate', 'Decelerate', Curves.decelerate),
  bounceIn('bounceIn', 'Bounce In', Curves.bounceIn),
  bounceOut('bounceOut', 'Bounce Out', Curves.bounceOut),
  bounceInOut('bounceInOut', 'Bounce In Out', Curves.bounceInOut),
  elasticOut('elasticOut', 'Elastic Out', Curves.elasticOut),
  easeOutBack('easeOutBack', 'Ease Out Back', Curves.easeOutBack);

  const AnimationCurvePreset(this.id, this.label, this.curve);

  /// Stable identifier used for storage.
  final String id;
  final String label;

  /// Curve to force, or null to keep each animation's own curve.
  final Curve? curve;

  static AnimationCurvePreset fromId(String? id) {
    return values.firstWhere(
      (AnimationCurvePreset preset) => preset.id == id,
      orElse: () => AnimationCurvePreset.system,
    );
  }
}

/// Full-screen tools that open on top of the panel.
enum LensPage { logs, network, device, animation }

/// Everything the user can tune in the Animation Toolbox.
@immutable
class AnimationSettings {
  const AnimationSettings({
    this.speed = 1.0,
    this.curve = AnimationCurvePreset.system,
    this.isPaused = false,
    this.isReduced = false,
    this.showFrameTiming = false,
    this.showHighlights = false,
    this.highlightSensitivity = 18.0,
    this.highlightIntervalMs = 120,
    this.highlightDecayMs = 450,
    this.highlightOpacity = 0.45,
  });

  static const double minSpeed = 0.25;
  static const double maxSpeed = 2.0;
  static const double minSensitivity = 5;
  static const double maxSensitivity = 60;
  static const int minIntervalMs = 60;
  static const int maxIntervalMs = 400;
  static const int minDecayMs = 150;
  static const int maxDecayMs = 1500;
  static const double minOpacity = 0.1;
  static const double maxOpacity = 0.9;

  final double speed;
  final AnimationCurvePreset curve;
  final bool isPaused;
  final bool isReduced;
  final bool showFrameTiming;
  final bool showHighlights;
  final double highlightSensitivity;
  final int highlightIntervalMs;
  final int highlightDecayMs;
  final double highlightOpacity;

  /// Whether any setting changes how the app looks or moves right now.
  bool get hasOverrides =>
      speed != 1.0 ||
      curve != AnimationCurvePreset.system ||
      isPaused ||
      isReduced ||
      showFrameTiming ||
      showHighlights;

  AnimationSettings copyWith({
    double? speed,
    AnimationCurvePreset? curve,
    bool? isPaused,
    bool? isReduced,
    bool? showFrameTiming,
    bool? showHighlights,
    double? highlightSensitivity,
    int? highlightIntervalMs,
    int? highlightDecayMs,
    double? highlightOpacity,
  }) {
    return AnimationSettings(
      speed: (speed ?? this.speed).clamp(minSpeed, maxSpeed),
      curve: curve ?? this.curve,
      isPaused: isPaused ?? this.isPaused,
      isReduced: isReduced ?? this.isReduced,
      showFrameTiming: showFrameTiming ?? this.showFrameTiming,
      showHighlights: showHighlights ?? this.showHighlights,
      highlightSensitivity: (highlightSensitivity ?? this.highlightSensitivity).clamp(
        minSensitivity,
        maxSensitivity,
      ),
      highlightIntervalMs: (highlightIntervalMs ?? this.highlightIntervalMs).clamp(
        minIntervalMs,
        maxIntervalMs,
      ),
      highlightDecayMs: (highlightDecayMs ?? this.highlightDecayMs).clamp(minDecayMs, maxDecayMs),
      highlightOpacity: (highlightOpacity ?? this.highlightOpacity).clamp(minOpacity, maxOpacity),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AnimationSettings &&
      other.speed == speed &&
      other.curve == curve &&
      other.isPaused == isPaused &&
      other.isReduced == isReduced &&
      other.showFrameTiming == showFrameTiming &&
      other.showHighlights == showHighlights &&
      other.highlightSensitivity == highlightSensitivity &&
      other.highlightIntervalMs == highlightIntervalMs &&
      other.highlightDecayMs == highlightDecayMs &&
      other.highlightOpacity == highlightOpacity;

  @override
  int get hashCode => Object.hash(
    speed,
    curve,
    isPaused,
    isReduced,
    showFrameTiming,
    showHighlights,
    highlightSensitivity,
    highlightIntervalMs,
    highlightDecayMs,
    highlightOpacity,
  );
}

/// Immutable snapshot of the FlutterLens UI and its overlays.
@immutable
class DebugToolsState {
  const DebugToolsState({
    this.isPanelOpen = false,
    this.page,
    this.isPickingColor = false,
    this.pickedColor,
    this.debugPaint = false,
    this.repaintRainbow = false,
    this.performanceOverlay = false,
    this.screenName = false,
    this.sizeInspector = false,
    this.currentScreen,
    this.animation = const AnimationSettings(),
    this.highlightFallbackReason,
  });

  final bool isPanelOpen;
  final LensPage? page;
  final bool isPickingColor;
  final Color? pickedColor;
  final bool debugPaint;
  final bool repaintRainbow;
  final bool performanceOverlay;
  final bool screenName;
  final bool sizeInspector;
  final String? currentScreen;
  final AnimationSettings animation;

  /// Why the motion heatmap is replaced by the simpler activity glow, or null
  /// when the heatmap works.
  final String? highlightFallbackReason;

  /// Whether any overlay or override is changing the app right now.
  bool get hasActiveTools =>
      debugPaint ||
      repaintRainbow ||
      performanceOverlay ||
      screenName ||
      sizeInspector ||
      animation.hasOverrides;

  DebugToolsState copyWith({
    bool? isPanelOpen,
    Object? page = _unchanged,
    bool? isPickingColor,
    Object? pickedColor = _unchanged,
    bool? debugPaint,
    bool? repaintRainbow,
    bool? performanceOverlay,
    bool? screenName,
    bool? sizeInspector,
    Object? currentScreen = _unchanged,
    AnimationSettings? animation,
    Object? highlightFallbackReason = _unchanged,
  }) {
    return DebugToolsState(
      isPanelOpen: isPanelOpen ?? this.isPanelOpen,
      page: identical(page, _unchanged) ? this.page : page as LensPage?,
      isPickingColor: isPickingColor ?? this.isPickingColor,
      pickedColor: identical(pickedColor, _unchanged) ? this.pickedColor : pickedColor as Color?,
      debugPaint: debugPaint ?? this.debugPaint,
      repaintRainbow: repaintRainbow ?? this.repaintRainbow,
      performanceOverlay: performanceOverlay ?? this.performanceOverlay,
      screenName: screenName ?? this.screenName,
      sizeInspector: sizeInspector ?? this.sizeInspector,
      currentScreen: identical(currentScreen, _unchanged)
          ? this.currentScreen
          : currentScreen as String?,
      animation: animation ?? this.animation,
      highlightFallbackReason: identical(highlightFallbackReason, _unchanged)
          ? this.highlightFallbackReason
          : highlightFallbackReason as String?,
    );
  }
}

const Object _unchanged = Object();
