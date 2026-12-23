import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/utils/device_info_manager.dart';
import 'package:flutter_debug_tools/src/utils/lens_preferences.dart';

/// A short confirmation shown at the bottom of the screen.
@immutable
class LensToastMessage {
  const LensToastMessage(this.text, this.id);

  final String text;
  final int id;
}

/// Owns [DebugToolsState] and every action that changes it.
///
/// Global framework switches (time dilation, debug paint) are applied here, so
/// they change exactly when the state does and never while widgets build.
class LensController {
  LensController._();

  static final LensController instance = LensController._();

  final ValueNotifier<DebugToolsState> state = ValueNotifier<DebugToolsState>(
    const DebugToolsState(),
  );
  final ValueNotifier<LensToastMessage?> toast = ValueNotifier<LensToastMessage?>(null);

  /// Where the edge tray sits: side and vertical position from 0 to 1.
  ({bool isLeft, double fraction}) trayPosition = (isLeft: false, fraction: 0.45);

  bool _isAttached = false;
  bool _hasRestored = false;
  int _toastId = 0;
  double _appliedTimeDilation = 1.0;

  DebugToolsState get _value => state.value;

  LensPreferences get _preferences => LensPreferences.instance;

  /// Called when an enabled FlutterLens enters the tree.
  void attach() {
    _isAttached = true;
    _applyFrameworkFlags();
    if (!_hasRestored) {
      _hasRestored = true;
      unawaited(_restore());
    }
  }

  /// Called when FlutterLens leaves the tree or is disabled.
  ///
  /// Global switches that FlutterLens changed go back to their defaults.
  void detach() {
    _isAttached = false;
    state.value = _value.copyWith(isPanelOpen: false, page: null, isPickingColor: false);
    toast.value = null;
    _applyFrameworkFlags();
    unawaited(_preferences.flush());
  }

  Future<void> _restore() async {
    final LensPreferencesReader? stored = await _preferences.read();
    if (stored == null) {
      return;
    }
    trayPosition = (
      isLeft: stored.get<bool>('trayIsLeft') ?? false,
      fraction: (stored.get<double>('trayFraction') ?? 0.45).clamp(0.0, 1.0),
    );
    const AnimationSettings defaults = AnimationSettings();
    _update(
      _value.copyWith(
        debugPaint: stored.get<bool>('debugPaintSizeEnabled'),
        repaintRainbow:
            stored.get<bool>('repaintRainbow') ??
            stored.get<bool>('debugRepaintTextRainbowEnabled'),
        performanceOverlay: stored.get<bool>('showPerformanceOverlay'),
        screenName: stored.get<bool>('shouldShowScreenName'),
        animation: defaults.copyWith(
          speed: stored.get<double>('animationSpeedFactor'),
          curve: AnimationCurvePreset.fromId(stored.get<String>('animationCurvePreset')),
          isPaused: stored.get<bool>('shouldPauseAnimations'),
          isReduced: stored.get<bool>('shouldDisableAnimations'),
          showFrameTiming: stored.get<bool>('shouldShowFrameTimingHud'),
          highlightSensitivity: stored.get<double>('animationHighlightSensitivity'),
          highlightIntervalMs: stored.get<int>('animationHighlightIntervalMs'),
          highlightDecayMs: stored.get<int>('animationHighlightDecayMs'),
          highlightOpacity: stored.get<double>('animationHighlightOpacity'),
        ),
      ),
    );
    if (stored.get<bool>('shouldShowAnimationHighlights') ?? false) {
      await setHighlights(true);
    }
  }

  void _update(DebugToolsState next) {
    state.value = next;
    _applyFrameworkFlags();
  }

  void _applyFrameworkFlags() {
    final double dilation = _isAttached ? 1.0 / _value.animation.speed : 1.0;
    if ((dilation - _appliedTimeDilation).abs() > 0.001) {
      _appliedTimeDilation = dilation;
      timeDilation = dilation;
    }
    if (!kDebugMode) {
      return;
    }
    final bool paint = _isAttached && _value.debugPaint;
    final bool rainbow = _isAttached && _value.repaintRainbow;
    if (paint != _appliedDebugPaint) {
      _appliedDebugPaint = paint;
      debugPaintSizeEnabled = paint;
      _repaintEverything();
    }
    if (rainbow != _appliedRainbow) {
      _appliedRainbow = rainbow;
      debugRepaintRainbowEnabled = rainbow;
      _repaintEverything();
    }
  }

  bool _appliedDebugPaint = false;
  bool _appliedRainbow = false;

  /// Debug paint flags are only read while painting, so nothing would change on
  /// screen until each render object happens to repaint on its own.
  void _repaintEverything() {
    void visit(RenderObject object) {
      object.markNeedsPaint();
      object.visitChildren(visit);
    }

    for (final RenderView view in RendererBinding.instance.renderViews) {
      view.visitChildren(visit);
    }
  }

  // Navigation -----------------------------------------------------------------

  /// Whether the system back action belongs to FlutterLens right now.
  ///
  /// The size inspector counts too: it blocks the app, so back has to leave it
  /// and not a screen the user cannot touch.
  bool get canHandleBack =>
      _value.page != null || _value.isPickingColor || _value.isPanelOpen || _value.sizeInspector;

  /// Closes the top-most FlutterLens surface. Returns whether there was one.
  bool handleBack() {
    if (_value.page != null) {
      closePage();
    } else if (_value.isPickingColor) {
      cancelColorPicker();
    } else if (_value.isPanelOpen) {
      closePanel();
    } else if (_value.sizeInspector) {
      setSizeInspector(false);
    } else {
      return false;
    }
    return true;
  }

  void openPanel() => _navigate(_value.copyWith(isPanelOpen: true));

  void closePanel() => _navigate(_value.copyWith(isPanelOpen: false));

  void openPage(LensPage page) => _navigate(_value.copyWith(page: page));

  void closePage() => _navigate(_value.copyWith(page: null));

  void startColorPicker() {
    _navigate(_value.copyWith(isPanelOpen: false, page: null, isPickingColor: true));
  }

  void cancelColorPicker() => _navigate(_value.copyWith(isPickingColor: false));

  void finishColorPicker(Color color) {
    _navigate(_value.copyWith(isPickingColor: false, pickedColor: color, isPanelOpen: true));
  }

  void clearPickedColor() => state.value = _value.copyWith(pickedColor: null);

  void _navigate(DebugToolsState next) {
    state.value = next;
    if (canHandleBack) {
      // Hides the app's keyboard, which would cover the tools.
      FocusManager.instance.primaryFocus?.unfocus();
    }
    if (canHandleBack && defaultTargetPlatform == TargetPlatform.android && !kIsWeb) {
      // With predictive back, Android only asks Flutter to handle the gesture
      // when told to. The app itself sets this only for its own routes.
      unawaited(
        SystemNavigator.setFrameworkHandlesBack(true).catchError((Object _) {
          // Older embedders do not implement this call.
        }),
      );
    }
  }

  // Overlays -------------------------------------------------------------------

  void setCurrentScreen(String? name) {
    if (name != _value.currentScreen) {
      state.value = _value.copyWith(currentScreen: name);
    }
  }

  void toggleDebugPaint() {
    _update(_value.copyWith(debugPaint: !_value.debugPaint));
    _preferences.write('debugPaintSizeEnabled', _value.debugPaint);
  }

  void toggleRepaintRainbow() {
    _update(_value.copyWith(repaintRainbow: !_value.repaintRainbow));
    _preferences.write('repaintRainbow', _value.repaintRainbow);
  }

  void togglePerformanceOverlay() {
    _update(_value.copyWith(performanceOverlay: !_value.performanceOverlay));
    _preferences.write('showPerformanceOverlay', _value.performanceOverlay);
  }

  void toggleScreenName() {
    _update(_value.copyWith(screenName: !_value.screenName));
    _preferences.write('shouldShowScreenName', _value.screenName);
  }

  /// Not stored: the inspector blocks app input, which would be confusing after
  /// a restart.
  void setSizeInspector(bool value) {
    _navigate(_value.copyWith(sizeInspector: value, isPanelOpen: value ? false : null));
  }

  /// Turns every overlay and animation override off.
  void resetTools() {
    _update(
      _value.copyWith(
        debugPaint: false,
        repaintRainbow: false,
        performanceOverlay: false,
        screenName: false,
        sizeInspector: false,
      ),
    );
    _preferences
      ..write('debugPaintSizeEnabled', false)
      ..write('repaintRainbow', false)
      ..write('showPerformanceOverlay', false)
      ..write('shouldShowScreenName', false);
    resetAnimation();
  }

  void setTrayPosition({required bool isLeft, required double fraction}) {
    trayPosition = (isLeft: isLeft, fraction: fraction);
    _preferences
      ..write('trayIsLeft', isLeft)
      ..write('trayFraction', fraction);
  }

  // Animation Toolbox ----------------------------------------------------------

  void setAnimation(AnimationSettings settings) {
    if (settings == _value.animation) {
      return;
    }
    _update(_value.copyWith(animation: settings));
    _preferences
      ..write('animationSpeedFactor', settings.speed)
      ..write('animationCurvePreset', settings.curve.id)
      ..write('shouldPauseAnimations', settings.isPaused)
      ..write('shouldDisableAnimations', settings.isReduced)
      ..write('shouldShowFrameTimingHud', settings.showFrameTiming)
      ..write('shouldShowAnimationHighlights', settings.showHighlights)
      ..write('animationHighlightSensitivity', settings.highlightSensitivity)
      ..write('animationHighlightIntervalMs', settings.highlightIntervalMs)
      ..write('animationHighlightDecayMs', settings.highlightDecayMs)
      ..write('animationHighlightOpacity', settings.highlightOpacity);
  }

  void resetAnimation() {
    setAnimation(const AnimationSettings());
    state.value = _value.copyWith(highlightFallbackReason: null);
  }

  /// Turns the motion heatmap on or off.
  ///
  /// Sampling frames crashes Impeller on Android 12 and older, so the SDK level
  /// is checked first and the activity glow is used there instead.
  Future<void> setHighlights(bool value) async {
    String? fallbackReason;
    if (value && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final int? sdk = (await DeviceInfoManager.instance.load()).androidSdk;
      if (sdk != null && sdk <= 31) {
        fallbackReason =
            'Android 12 and older can crash while frames are sampled, so this device shows '
            'overall activity instead of a heatmap.';
      }
    }
    state.value = _value.copyWith(highlightFallbackReason: fallbackReason);
    setAnimation(_value.animation.copyWith(showHighlights: value));
  }

  /// Switches to the activity glow after sampling failed on this renderer.
  void reportHighlightsUnavailable() {
    if (_value.highlightFallbackReason == null) {
      state.value = _value.copyWith(
        highlightFallbackReason:
            'This renderer cannot sample frames, so overall activity is shown instead of a '
            'heatmap.',
      );
    }
  }

  // Feedback -------------------------------------------------------------------

  void showToast(String text) => toast.value = LensToastMessage(text, ++_toastId);

  /// Copies [text] and confirms with a toast such as "Log copied".
  Future<void> copy(String text, {required String label}) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      showToast('$label copied');
    } catch (_) {
      showToast('Could not copy');
    }
  }

  /// Returns to a fresh state between tests.
  @visibleForTesting
  void reset() {
    _isAttached = false;
    _hasRestored = false;
    state.value = const DebugToolsState();
    toast.value = null;
    trayPosition = (isLeft: false, fraction: 0.45);
    _applyFrameworkFlags();
    _preferences.reset();
  }
}
