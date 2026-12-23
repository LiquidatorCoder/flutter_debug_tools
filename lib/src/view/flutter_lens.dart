import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/animation_curve_override.dart';
import 'package:flutter_debug_tools/src/debug_log_store.dart';
import 'package:flutter_debug_tools/src/debug_network_capture.dart';
import 'package:flutter_debug_tools/src/debug_network_store.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/utils/frame_sampler.dart';
import 'package:flutter_debug_tools/src/view/debug_animation_highlight_overlay.dart';
import 'package:flutter_debug_tools/src/view/debug_animation_toolbox_sheet.dart';
import 'package:flutter_debug_tools/src/view/debug_device_details_dialog.dart';
import 'package:flutter_debug_tools/src/view/debug_frame_timing_hud.dart';
import 'package:flutter_debug_tools/src/view/debug_indicator.dart';
import 'package:flutter_debug_tools/src/view/debug_logs_viewer.dart';
import 'package:flutter_debug_tools/src/view/debug_network_viewer.dart';
import 'package:flutter_debug_tools/src/view/debug_screen_details_widget.dart';
import 'package:flutter_debug_tools/src/view/debug_tools_panel.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/pixel_color_inspector.dart';
import 'package:flutter_debug_tools/src/view/render_box_inspector.dart';

/// Overlays debugging tools over your app.
///
/// Wrap your `MaterialApp`, `CupertinoApp` or `WidgetsApp`:
///
/// ```dart
/// FlutterLens(
///   builder: (context, showPerformanceOverlay, child) => MaterialApp(
///     showPerformanceOverlay: showPerformanceOverlay,
///     home: const HomeScreen(),
///   ),
/// )
/// ```
///
/// When [isEnabled] is false the app is returned untouched: no hooks are
/// installed and nothing is recorded.
class FlutterLens extends StatefulWidget {
  /// Creates the overlay around the app returned by [builder].
  const FlutterLens({super.key, this.child, this.isEnabled = kDebugMode, required this.builder});

  /// Builds the app.
  ///
  /// The `bool` says whether the Flutter performance overlay should be shown.
  /// Opening or closing tools does not call this again; it only runs when that
  /// flag, this widget, or an inherited widget it depends on changes.
  final Widget Function(BuildContext context, bool value, Widget? child) builder;

  /// Optional subtree passed through to [builder].
  final Widget? child;

  /// Whether the tools are available. Defaults to debug builds only.
  final bool isEnabled;

  @override
  State<FlutterLens> createState() => _FlutterLensState();
}

class _FlutterLensState extends State<FlutterLens> with WidgetsBindingObserver {
  final LensController _controller = LensController.instance;

  /// Moves the app between the enabled and disabled trees without losing state.
  final GlobalKey _appKey = GlobalKey(debugLabel: 'FlutterLens app');
  final FrameSampler _sampler = FrameSampler();

  Widget? _app;
  bool _appShowsPerformanceOverlay = false;
  bool _ownsLogHooks = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.isEnabled ? _enable() : _disable();
  }

  @override
  void didUpdateWidget(FlutterLens oldWidget) {
    super.didUpdateWidget(oldWidget);
    _app = null;
    if (oldWidget.isEnabled != widget.isEnabled) {
      widget.isEnabled ? _enable() : _disable();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.isEnabled) {
      _controller.detach();
      _removeOwnHooks();
    }
    super.dispose();
  }

  void _enable() {
    DebugLogStore.instance.isCapturing = true;
    DebugNetworkStore.instance.isCapturing = true;
    if (!DebugLogCapture.isInstalled) {
      DebugLogCapture.install();
      _ownsLogHooks = true;
    }
    installDebugNetworkCapture();
    _controller.attach();
  }

  void _disable() {
    // main() may have started capturing before this widget was built.
    DebugLogStore.instance
      ..isCapturing = false
      ..clear();
    DebugNetworkStore.instance
      ..isCapturing = false
      ..clear();
    DebugLogCapture.uninstall();
    uninstallDebugNetworkCapture();
    _ownsLogHooks = false;
    _controller.detach();
  }

  /// Leaves hooks from `DebugLogCapture.runApp` alone; they belong to `main()`.
  void _removeOwnHooks() {
    if (_ownsLogHooks) {
      DebugLogCapture.uninstall();
      uninstallDebugNetworkCapture();
      _ownsLogHooks = false;
    }
  }

  // System back ----------------------------------------------------------------

  @override
  Future<bool> didPopRoute() async => widget.isEnabled && _controller.handleBack();

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      widget.isEnabled && _controller.canHandleBack;

  @override
  void handleCommitBackGesture() => _controller.handleBack();

  /// Returns the same widget instance until something the app can see changes,
  /// so opening a tool or dragging a slider never rebuilds the whole app.
  Widget _buildApp(bool showPerformanceOverlay) {
    if (_app == null || _appShowsPerformanceOverlay != showPerformanceOverlay) {
      _appShowsPerformanceOverlay = showPerformanceOverlay;
      _app = _AppHost(
        key: _appKey,
        builder: widget.builder,
        showPerformanceOverlay: showPerformanceOverlay,
        child: widget.child,
      );
    }
    return _app!;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEnabled) {
      return _buildApp(false);
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ValueListenableBuilder<DebugToolsState>(
            valueListenable: _controller.state,
            builder: (BuildContext context, DebugToolsState state, _) => _buildAppLayer(state),
          ),
          LensEnvironment(
            child: _LensLayer(controller: _controller, sampler: _sampler),
          ),
        ],
      ),
    );
  }

  /// Every wrapper is always present and only switches flags. Adding or removing
  /// one would remount the app and reset its state.
  Widget _buildAppLayer(DebugToolsState state) {
    return RenderBoxInspector(
      isEnabled: state.sizeInspector,
      onClose: () => _controller.setSizeInspector(false),
      child: RepaintBoundary(
        key: _sampler.boundaryKey,
        child: FlutterLensAnimationCurveScope(
          overrideCurve: state.animation.curve.curve,
          child: TickerMode(
            enabled: !state.animation.isPaused,
            child: _ReducedMotion(
              isForced: state.animation.isReduced,
              child: ExcludeSemantics(
                // Screen readers must not reach the app behind an open tool.
                excluding: state.isPanelOpen || state.page != null || state.isPickingColor,
                child: _buildApp(state.performanceOverlay),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppHost extends StatelessWidget {
  const _AppHost({
    super.key,
    required this.builder,
    required this.showPerformanceOverlay,
    required this.child,
  });

  final Widget Function(BuildContext context, bool value, Widget? child) builder;
  final bool showPerformanceOverlay;
  final Widget? child;

  @override
  Widget build(BuildContext context) => builder(context, showPerformanceOverlay, child);
}

/// Adds to the system's reduced-motion setting and never overrides it.
class _ReducedMotion extends StatelessWidget {
  const _ReducedMotion({required this.isForced, required this.child});

  final bool isForced;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData data = MediaQuery.of(context);
    return MediaQuery(data: isForced ? data.copyWith(disableAnimations: true) : data, child: child);
  }
}

/// Everything FlutterLens draws on top of the app.
class _LensLayer extends StatelessWidget {
  const _LensLayer({required this.controller, required this.sampler});

  final LensController controller;
  final FrameSampler sampler;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DebugToolsState>(
      valueListenable: controller.state,
      builder: (BuildContext context, DebugToolsState state, _) {
        final LensPage? page = state.page;
        final bool isIdle = !state.isPanelOpen && page == null && !state.isPickingColor;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (state.animation.showHighlights)
              state.highlightFallbackReason == null
                  ? DebugAnimationHighlightOverlay(
                      sampler: sampler,
                      settings: state.animation,
                      onUnavailable: controller.reportHighlightsUnavailable,
                    )
                  : DebugActivityOverlay(opacity: state.animation.highlightOpacity),
            if (state.animation.showFrameTiming) const DebugFrameTimingHud(),
            // The size inspector and the color picker need the same spot.
            if (state.screenName && !state.sizeInspector && !state.isPickingColor)
              DebugScreenDetailsWidget(screenName: state.currentScreen),
            if (state.isPickingColor)
              PixelColorInspector(
                sampler: sampler,
                onColorPicked: controller.finishColorPicker,
                onCancel: controller.cancelColorPicker,
              ),
            DebugIndicator(
              isVisible: isIdle,
              hasActiveTools: state.hasActiveTools,
              onOpen: controller.openPanel,
            ),
            LensSheet(
              isVisible: state.isPanelOpen,
              onClose: controller.closePanel,
              semanticLabel: 'FlutterLens tools',
              blurBackdrop: true,
              // A covered panel must not keep the ticker, and so the app, busy.
              child: TickerMode(
                enabled: page == null,
                child: DebugToolsPanel(state: state),
              ),
            ),
            LensPresence(
              isVisible: page != null,
              scale: 0.985,
              scaleAlignment: Alignment.bottomCenter,
              child: switch (page) {
                LensPage.logs => DebugLogsViewer(onClose: controller.closePage),
                LensPage.network => DebugNetworkViewer(onClose: controller.closePage),
                LensPage.device => DebugDeviceDetailsPage(onClose: controller.closePage),
                LensPage.animation => DebugAnimationToolboxPage(
                  state: state,
                  onClose: controller.closePage,
                ),
                null => const SizedBox.shrink(),
              },
            ),
            const LensToastHost(),
          ],
        );
      },
    );
  }
}
