import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

/// One labelled value on the Device Details page.
@immutable
class DeviceSpec {
  const DeviceSpec(this.label, this.value, {this.isPrivate = false});

  final String label;
  final String value;

  /// Identifies a person or a device, so it is left out of "Copy all".
  final bool isPrivate;
}

/// Hardware and operating system details for the current platform.
@immutable
class DeviceDetails {
  const DeviceDetails({
    required this.title,
    required this.subtitle,
    this.system = const <DeviceSpec>[],
    this.hardware = const <DeviceSpec>[],
    this.androidSdk,
  });

  final String title;
  final String subtitle;
  final List<DeviceSpec> system;
  final List<DeviceSpec> hardware;
  final int? androidSdk;
}

/// Reads device information once and keeps the result.
class DeviceInfoManager {
  DeviceInfoManager._();

  static final DeviceInfoManager instance = DeviceInfoManager._();

  Future<DeviceDetails>? _details;

  /// Loads details for the current platform. Never throws.
  Future<DeviceDetails> load() => _details ??= _read();

  Future<DeviceDetails> _read() async {
    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (kIsWeb) {
        return _web(await plugin.webBrowserInfo);
      }
      return switch (defaultTargetPlatform) {
        TargetPlatform.android => _android(await plugin.androidInfo),
        TargetPlatform.iOS => _ios(await plugin.iosInfo),
        TargetPlatform.macOS => _macOs(await plugin.macOsInfo),
        TargetPlatform.windows => _windows(await plugin.windowsInfo),
        TargetPlatform.linux => _linux(await plugin.linuxInfo),
        _ => _unknown(),
      };
    } catch (_) {
      return _unknown();
    }
  }

  DeviceDetails _unknown() {
    return DeviceDetails(
      title: 'Unknown device',
      subtitle: kIsWeb ? 'Web' : defaultTargetPlatform.name,
    );
  }

  DeviceDetails _android(AndroidDeviceInfo info) {
    return DeviceDetails(
      title: '${_capitalize(info.manufacturer)} ${info.model}',
      subtitle: 'Android ${info.version.release} (API ${info.version.sdkInt})',
      androidSdk: info.version.sdkInt,
      system: _specs(<String, Object?>{
        'Android': info.version.release,
        'API level': info.version.sdkInt,
        'Security patch': info.version.securityPatch,
        'Build': info.display,
      }),
      hardware: _specs(<String, Object?>{
        'Brand': info.brand,
        'Model': info.model,
        'Device': info.device,
        'Product': info.product,
        'Board': info.board,
        'ABIs': info.supportedAbis.join(', '),
        'Type': info.isPhysicalDevice ? 'Physical device' : 'Emulator',
      }),
    );
  }

  DeviceDetails _ios(IosDeviceInfo info) {
    // The plugin does not know the marketing name of devices newer than itself.
    final String model = info.modelName.startsWith('Unknown') ? info.model : info.modelName;
    return DeviceDetails(
      title: model,
      subtitle: '${info.systemName} ${info.systemVersion}',
      system: <DeviceSpec>[
        ..._specs(<String, Object?>{'System': info.systemName, 'Version': info.systemVersion}),
        if (info.identifierForVendor != null)
          DeviceSpec('Identifier for vendor', info.identifierForVendor!, isPrivate: true),
      ],
      hardware: <DeviceSpec>[
        ..._specs(<String, Object?>{
          'Model': model,
          'Machine': info.utsname.machine,
          'Memory': '${_gigabytes(info.physicalRamSize * 1024 * 1024)} GB',
          'Type': info.isPhysicalDevice ? 'Physical device' : 'Simulator',
        }),
        DeviceSpec('Device name', info.name, isPrivate: true),
      ],
    );
  }

  DeviceDetails _macOs(MacOsDeviceInfo info) {
    final String version = '${info.majorVersion}.${info.minorVersion}.${info.patchVersion}';
    return DeviceDetails(
      title: info.modelName,
      subtitle: 'macOS $version',
      system: _specs(<String, Object?>{'macOS': version, 'Kernel': info.osRelease}),
      hardware: <DeviceSpec>[
        ..._specs(<String, Object?>{
          'Model': info.model,
          'Architecture': info.arch,
          'Active CPUs': info.activeCPUs,
          'Memory': '${_gigabytes(info.memorySize)} GB',
        }),
        DeviceSpec('Computer name', info.computerName, isPrivate: true),
      ],
    );
  }

  DeviceDetails _windows(WindowsDeviceInfo info) {
    return DeviceDetails(
      title: info.productName,
      subtitle: '${info.displayVersion} (build ${info.buildNumber})',
      system: _specs(<String, Object?>{
        'Edition': info.editionId,
        'Release': info.displayVersion,
        'Build': info.buildNumber,
      }),
      hardware: <DeviceSpec>[
        ..._specs(<String, Object?>{
          'CPU cores': info.numberOfCores,
          'Memory': '${(info.systemMemoryInMegabytes / 1024).toStringAsFixed(0)} GB',
        }),
        DeviceSpec('Computer name', info.computerName, isPrivate: true),
      ],
    );
  }

  DeviceDetails _linux(LinuxDeviceInfo info) {
    return DeviceDetails(
      title: info.prettyName,
      subtitle: 'Linux',
      system: _specs(<String, Object?>{
        'Distribution': info.name,
        'Version': info.version,
        'Code name': info.versionCodename,
        'Variant': info.variant,
      }),
    );
  }

  DeviceDetails _web(WebBrowserInfo info) {
    return DeviceDetails(
      title: _capitalize(info.browserName.name),
      subtitle: info.platform ?? 'Web',
      system: _specs(<String, Object?>{'Language': info.language, 'User agent': info.userAgent}),
      hardware: _specs(<String, Object?>{
        'CPU threads': info.hardwareConcurrency,
        'Memory': info.deviceMemory == null ? null : '${info.deviceMemory!.toStringAsFixed(0)} GB',
        'Touch points': info.maxTouchPoints,
      }),
    );
  }

  static List<DeviceSpec> _specs(Map<String, Object?> values) {
    return <DeviceSpec>[
      for (final MapEntry<String, Object?> entry in values.entries)
        if (entry.value != null && '${entry.value}'.trim().isNotEmpty)
          DeviceSpec(entry.key, '${entry.value}'.trim()),
    ];
  }

  static String _gigabytes(int bytes) => (bytes / (1024 * 1024 * 1024)).toStringAsFixed(0);

  static String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}
