import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/debug_log_store.dart';
import 'package:flutter_debug_tools/src/debug_network_store.dart';
import 'package:flutter_debug_tools/src/flutter_debug_tools_version.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/utils/dart_runtime_info.dart';
import 'package:flutter_debug_tools/src/view/debug_indicator.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Tool grid, picked color and version ticker shown in the main sheet.
class DebugToolsPanel extends StatelessWidget {
  const DebugToolsPanel({super.key, required this.state});

  final DebugToolsState state;

  LensController get _controller => LensController.instance;

  /// Debug paint and the repaint rainbow only exist in debug builds.
  VoidCallback _debugOnly(VoidCallback action) {
    return kDebugMode ? action : () => _controller.showToast('Only available in debug builds');
  }

  @override
  Widget build(BuildContext context) {
    final Color? color = state.pickedColor;
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 12, 8),
            child: Row(
              children: <Widget>[
                const LensLogo(size: 26),
                const SizedBox(width: 10),
                const Expanded(child: Text('FlutterLens', style: LensText.title)),
                AnimatedSwitcher(
                  duration: LensMotion.quick,
                  child: state.hasActiveTools
                      ? LensTextButton(label: 'Turn all off', onTap: _controller.resetTools)
                      : const SizedBox(height: 44),
                ),
                const SizedBox(width: 4),
                LensIconButton(
                  icon: LensIcons.close,
                  label: 'Close FlutterLens',
                  onTap: _controller.closePanel,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: LensMotion.isReduced(context) ? Duration.zero : LensMotion.enter,
            curve: LensMotion.easeOut,
            alignment: Alignment.topCenter,
            child: color == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _PickedColorCard(color: color),
                  ),
          ),
          const _GroupLabel('Inspect'),
          _ToolGrid(
            children: <Widget>[
              ValueListenableBuilder<List<DebugLogEntry>>(
                valueListenable: DebugLogStore.instance.logs,
                builder: (BuildContext context, List<DebugLogEntry> logs, _) => _ToolButton(
                  label: 'Logs',
                  icon: LensIcons.logs,
                  badge: logs
                      .where((DebugLogEntry entry) => entry.level == DebugLogLevel.error)
                      .length,
                  badgeNoun: 'error',
                  onTap: () => _controller.openPage(LensPage.logs),
                ),
              ),
              ValueListenableBuilder<List<DebugNetworkEntry>>(
                valueListenable: DebugNetworkStore.instance.entries,
                builder: (BuildContext context, List<DebugNetworkEntry> entries, _) => _ToolButton(
                  label: 'Network',
                  icon: LensIcons.network,
                  badge: entries
                      .where(
                        (DebugNetworkEntry entry) =>
                            entry.state == DebugNetworkRequestState.failure,
                      )
                      .length,
                  badgeNoun: 'failed request',
                  onTap: () => _controller.openPage(LensPage.network),
                ),
              ),
              _ToolButton(
                label: 'Animation',
                icon: LensIcons.animation,
                isActive: state.animation.hasOverrides,
                onTap: () => _controller.openPage(LensPage.animation),
              ),
              _ToolButton(
                label: 'Color picker',
                icon: LensIcons.dropper,
                onTap: _controller.startColorPicker,
              ),
              _ToolButton(
                label: 'Device',
                icon: LensIcons.phone,
                onTap: () => _controller.openPage(LensPage.device),
              ),
            ],
          ),
          const _GroupLabel('Overlays'),
          _ToolGrid(
            children: <Widget>[
              _ToolButton(
                label: 'Debug paint',
                icon: LensIcons.grid,
                isToggle: true,
                isActive: state.debugPaint,
                onTap: _debugOnly(_controller.toggleDebugPaint),
              ),
              _ToolButton(
                label: 'Size info',
                icon: LensIcons.ruler,
                isToggle: true,
                isActive: state.sizeInspector,
                onTap: () => _controller.setSizeInspector(!state.sizeInspector),
              ),
              _ToolButton(
                label: 'Repaint rainbow',
                icon: LensIcons.sparkle,
                isToggle: true,
                isActive: state.repaintRainbow,
                onTap: _debugOnly(_controller.toggleRepaintRainbow),
              ),
              _ToolButton(
                label: 'Perf overlay',
                icon: LensIcons.performance,
                isToggle: true,
                isActive: state.performanceOverlay,
                onTap: _controller.togglePerformanceOverlay,
              ),
              _ToolButton(
                label: 'Screen name',
                icon: LensIcons.signpost,
                isToggle: true,
                isActive: state.screenName,
                onTap: _controller.toggleScreenName,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _VersionTicker(),
          SizedBox(height: MediaQuery.viewPaddingOf(context).bottom),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Semantics(
        header: true,
        child: Text(text, style: LensText.label.copyWith(color: LensColors.textFaint)),
      ),
    );
  }
}

/// Five equal columns, or four on very narrow screens.
class _ToolGrid extends StatelessWidget {
  const _ToolGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final int columns = constraints.maxWidth < 310 ? 4 : 5;
          final double width = (constraints.maxWidth / columns).floorToDouble();
          return Wrap(
            runSpacing: 12,
            children: <Widget>[
              for (final Widget child in children) SizedBox(width: width, child: child),
            ],
          );
        },
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isActive = false,
    this.isToggle = false,
    this.badge = 0,
    this.badgeNoun = '',
  });

  static const double _size = 54;

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;
  final bool isToggle;
  final int badge;
  final String badgeNoun;

  @override
  Widget build(BuildContext context) {
    return LensPressable(
      label: badge == 0 ? label : '$label, $badge $badgeNoun${badge == 1 ? '' : 's'}',
      isToggled: isToggle ? isActive : null,
      pressedScale: 0.94,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox.square(
              dimension: _size,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: LensColors.raised,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: LensColors.line),
                    ),
                  ),
                  AnimatedOpacity(
                    opacity: isActive ? 1 : 0,
                    duration: LensMotion.quick,
                    curve: Curves.easeOut,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LensColors.accent,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: LensColors.pink.withValues(alpha: 0.35), blurRadius: 14),
                        ],
                      ),
                    ),
                  ),
                  Center(
                    child: Icon(
                      icon,
                      size: 23,
                      color: isActive ? LensColors.text : LensColors.textMuted,
                    ),
                  ),
                  if (badge > 0)
                    Positioned(
                      top: -5,
                      right: -5,
                      child: Container(
                        height: 20,
                        constraints: const BoxConstraints(minWidth: 20),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: LensColors.red,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: LensColors.background, width: 2),
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          textScaler: TextScaler.noScaling,
                          style: LensText.caption.copyWith(
                            fontSize: 10,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: LensColors.background,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: LensText.caption.copyWith(
                height: 1.2,
                color: isActive ? LensColors.text : LensColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickedColorCard extends StatelessWidget {
  const _PickedColorCard({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    int channel(double value) => (value * 255).round().clamp(0, 255);
    final HSLColor hsl = HSLColor.fromColor(color);
    final String hex = formatLensHex(color);
    final String rgb = '${channel(color.r)}, ${channel(color.g)}, ${channel(color.b)}';
    final String hslText =
        '${hsl.hue.round()}, ${(hsl.saturation * 100).round()}%, '
        '${(hsl.lightness * 100).round()}%';

    return LensCard(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      child: Row(
        children: <Widget>[
          Container(
            width: 64,
            height: 108,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LensColors.lineStrong),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              children: <Widget>[
                _ColorValue(name: 'HEX', value: hex),
                _ColorValue(name: 'RGB', value: rgb),
                _ColorValue(name: 'HSL', value: hslText),
              ],
            ),
          ),
          LensTextButton(label: 'Clear', onTap: LensController.instance.clearPickedColor),
        ],
      ),
    );
  }
}

class _ColorValue extends StatelessWidget {
  const _ColorValue({required this.name, required this.value});

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    return LensPressable(
      label: 'Copy $name $value',
      focusRadius: 10,
      onTap: () => LensController.instance.copy(value, label: '$name value'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        child: Row(
          children: <Widget>[
            SizedBox(width: 40, child: Text(name, style: LensText.caption)),
            Flexible(child: Text(value, style: LensText.label)),
            const SizedBox(width: 8),
            const Icon(LensIcons.copy, size: 13, color: LensColors.textFaint),
          ],
        ),
      ),
    );
  }
}

/// Slowly scrolling row of app, package and SDK versions.
class _VersionTicker extends StatefulWidget {
  const _VersionTicker();

  @override
  State<_VersionTicker> createState() => _VersionTickerState();
}

class _VersionTickerState extends State<_VersionTicker> with SingleTickerProviderStateMixin {
  static const double _pixelsPerSecond = 26;

  static String? _appVersion;

  final GlobalKey _segmentKey = GlobalKey();
  late final AnimationController _controller = AnimationController(vsync: this);
  double _segmentWidth = 0;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Text scale or reduced motion may have changed.
    _measureAfterLayout();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadAppVersion() async {
    if (_appVersion != null) {
      return;
    }
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      _appVersion = info.buildNumber.isEmpty ? info.version : '${info.version}+${info.buildNumber}';
    } catch (_) {
      _appVersion = 'unknown';
    }
    if (mounted) {
      setState(() {});
      _measureAfterLayout();
    }
  }

  void _measureAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final double width = _segmentKey.currentContext?.size?.width ?? 0;
      if (!mounted || width <= 0) {
        return;
      }
      if (LensMotion.isReduced(context)) {
        _controller.stop();
        _controller.value = 0;
      } else if (width != _segmentWidth || !_controller.isAnimating) {
        _segmentWidth = width;
        _controller.repeat(
          period: Duration(milliseconds: (width / _pixelsPerSecond * 1000).round()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const String mode = kReleaseMode
        ? 'release'
        : kProfileMode
        ? 'profile'
        : 'debug';
    const String flutter = String.fromEnvironment('FLUTTER_VERSION', defaultValue: 'unknown');
    final List<(String, String)> items = <(String, String)>[
      ('App', _appVersion ?? '…'),
      ('FlutterLens', flutterDebugToolsVersion),
      ('Flutter', flutter),
      ('Dart', getDartRuntimeVersion()),
      ('Build', mode),
    ];
    final Widget segment = _TickerSegment(items: items);

    return LensPressable(
      label:
          'Copy versions: '
          '${items.map(((String, String) item) => '${item.$1} ${item.$2}').join(', ')}',
      pressedScale: 1,
      focusRadius: 0,
      onTap: () => LensController.instance.copy(
        items.map(((String, String) item) => '${item.$1}: ${item.$2}').join('\n'),
        label: 'Versions',
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: LensColors.line)),
        ),
        child: SizedBox(
          height: 40,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              maxWidth: double.infinity,
              child: AnimatedBuilder(
                animation: _controller,
                // Painted once; only the offset changes per frame.
                child: RepaintBoundary(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      KeyedSubtree(key: _segmentKey, child: segment),
                      segment,
                      segment,
                    ],
                  ),
                ),
                builder: (BuildContext context, Widget? child) => Transform.translate(
                  offset: Offset(-_controller.value * _segmentWidth, 0),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TickerSegment extends StatelessWidget {
  const _TickerSegment({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (String name, String value) in items) ...<Widget>[
          const SizedBox(width: 20),
          Text(name, style: LensText.caption),
          const SizedBox(width: 6),
          Text(value, style: LensText.caption.copyWith(color: LensColors.text)),
        ],
      ],
    );
  }
}
