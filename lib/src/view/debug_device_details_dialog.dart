import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/utils/device_info_manager.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Hardware, system and display details of the current device.
class DebugDeviceDetailsPage extends StatefulWidget {
  const DebugDeviceDetailsPage({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<DebugDeviceDetailsPage> createState() => _DebugDeviceDetailsPageState();
}

class _DebugDeviceDetailsPageState extends State<DebugDeviceDetailsPage> {
  final Future<DeviceDetails> _details = DeviceInfoManager.instance.load();

  List<DeviceSpec> _displaySpecs(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final Size physical = View.of(context).physicalSize;
    final double refreshRate = View.of(context).display.refreshRate;
    final EdgeInsets insets = media.viewPadding;
    String size(Size value) => '${value.width.round()} × ${value.height.round()}';
    return <DeviceSpec>[
      DeviceSpec('Logical size', size(media.size)),
      DeviceSpec('Physical size', '${size(physical)} px'),
      DeviceSpec('Pixel ratio', '${_trim(media.devicePixelRatio)}×'),
      if (refreshRate > 0) DeviceSpec('Refresh rate', '${refreshRate.round()} Hz'),
      DeviceSpec(
        'Safe area',
        'top ${_trim(insets.top)}, bottom ${_trim(insets.bottom)}, '
            'left ${_trim(insets.left)}, right ${_trim(insets.right)}',
      ),
      DeviceSpec('Text scale', '${_trim(View.of(context).platformDispatcher.textScaleFactor)}×'),
      DeviceSpec('Theme', media.platformBrightness == Brightness.dark ? 'Dark' : 'Light'),
      DeviceSpec('Locale', View.of(context).platformDispatcher.locale.toLanguageTag()),
    ];
  }

  static String _trim(double value) {
    final String text = value.toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void _copyAll(DeviceDetails details, List<DeviceSpec> display) {
    String section(String title, List<DeviceSpec> specs) => <String>[
      title,
      for (final DeviceSpec spec in specs)
        if (!spec.isPrivate) '${spec.label}: ${spec.value}',
    ].join('\n');

    LensController.instance.copy(
      <String>[
        '${details.title} (${details.subtitle})',
        section('DISPLAY', display),
        if (details.system.isNotEmpty) section('SYSTEM', details.system),
        if (details.hardware.isNotEmpty) section('HARDWARE', details.hardware),
      ].join('\n\n'),
      label: 'Device details',
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DeviceDetails>(
      future: _details,
      builder: (BuildContext context, AsyncSnapshot<DeviceDetails> snapshot) {
        final DeviceDetails? details = snapshot.data;
        final List<DeviceSpec> display = _displaySpecs(context);
        return LensPageScaffold(
          title: 'Device',
          onClose: widget.onClose,
          actions: <Widget>[
            if (details != null)
              LensIconButton(
                icon: LensIcons.copy,
                label: 'Copy all details',
                onTap: () => _copyAll(details, display),
              ),
          ],
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.viewPaddingOf(context).bottom),
            children: <Widget>[
              if (details != null)
                _DeviceHeader(details: details, isWide: MediaQuery.sizeOf(context).width > 700),
              // Known without asking the platform, so it never waits for it.
              _SpecCard(title: 'Display', specs: display),
              if (details != null && details.system.isNotEmpty)
                _SpecCard(title: 'System', specs: details.system),
              if (details != null && details.hardware.isNotEmpty)
                _SpecCard(title: 'Hardware', specs: details.hardware),
            ],
          ),
        );
      },
    );
  }
}

class _DeviceHeader extends StatelessWidget {
  const _DeviceHeader({required this.details, required this.isWide});

  final DeviceDetails details;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return LensCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LensColors.accent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(isWide ? LensIcons.laptop : LensIcons.phone, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(details.title, style: LensText.title),
                const SizedBox(height: 2),
                Text(details.subtitle, style: LensText.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecCard extends StatelessWidget {
  const _SpecCard({required this.title, required this.specs});

  final String title;
  final List<DeviceSpec> specs;

  @override
  Widget build(BuildContext context) {
    return LensCard(
      title: title,
      child: Column(
        children: <Widget>[
          for (final (int index, DeviceSpec spec) in specs.indexed) ...<Widget>[
            if (index > 0) const LensDivider(indent: 14),
            LensPressable(
              label: 'Copy ${spec.label}: ${spec.value}',
              pressedScale: 1,
              focusRadius: 0,
              onTap: () => LensController.instance.copy(spec.value, label: spec.label),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(spec.label, style: LensText.body),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Text(
                        spec.value,
                        textAlign: TextAlign.right,
                        style: LensText.body.copyWith(
                          color: LensColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
