import 'package:flutter/widgets.dart';

/// Colors of the FlutterLens UI. It is always dark, whatever the app uses.
abstract final class LensColors {
  static const Color background = Color(0xFF0E0E11);
  static const Color surface = Color(0xFF151519);
  static const Color raised = Color(0xFF1E1E24);
  static const Color line = Color(0x14FFFFFF);
  static const Color lineStrong = Color(0x29FFFFFF);
  static const Color fill = Color(0x0DFFFFFF);
  static const Color fillStrong = Color(0x1AFFFFFF);

  static const Color text = Color(0xFFF5F5F7);
  static const Color textMuted = Color(0xFFB4B4BD);
  static const Color textFaint = Color(0xFF8D8D98);

  static const Color orange = Color(0xFFF7A250);
  static const Color pink = Color(0xFFEE5C8A);
  static const Color violet = Color(0xFF5A3386);
  static const Color green = Color(0xFF4ADE80);
  static const Color red = Color(0xFFFF6B6B);
  static const Color blue = Color(0xFF6CB2FF);

  static const LinearGradient accent = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFF7A250), Color(0xFFE24A79), Color(0xFF5A3386)],
  );
}

/// Text styles of the FlutterLens UI.
abstract final class LensText {
  static const String family = 'packages/flutter_debug_tools/DMSans';

  static const TextStyle title = TextStyle(
    fontFamily: family,
    fontSize: 18,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: LensColors.text,
    decoration: TextDecoration.none,
  );

  static const TextStyle heading = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
    color: LensColors.text,
    decoration: TextDecoration.none,
  );

  static const TextStyle body = TextStyle(
    fontFamily: family,
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: LensColors.textMuted,
    decoration: TextDecoration.none,
  );

  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: LensColors.text,
    decoration: TextDecoration.none,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  static const TextStyle caption = TextStyle(
    fontFamily: family,
    fontSize: 11,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: LensColors.textFaint,
    decoration: TextDecoration.none,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  static const TextStyle code = TextStyle(
    fontFamily: 'Menlo',
    fontFamilyFallback: <String>['Roboto Mono', 'monospace', 'Consolas', 'Courier New'],
    fontSize: 11.5,
    height: 1.5,
    fontWeight: FontWeight.w400,
    color: LensColors.text,
    decoration: TextDecoration.none,
  );
}

/// Durations and curves of the FlutterLens UI.
abstract final class LensMotion {
  static const Duration press = Duration(milliseconds: 110);
  static const Duration quick = Duration(milliseconds: 160);
  static const Duration enter = Duration(milliseconds: 280);
  static const Duration exit = Duration(milliseconds: 180);

  /// Fast start, long settle. Used for everything that enters.
  static const Curve easeOut = Cubic(0.16, 1, 0.3, 1);

  /// Critically damped, so a sheet follows a flick without bouncing.
  static final SpringDescription spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 380,
  );

  /// Whether the system asks for less motion.
  static bool isReduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Icons used by FlutterLens.
///
/// They ship with the package as a small subset of Material Icons, so they show
/// up even in apps without `uses-material-design: true`.
abstract final class LensIcons {
  static const String _family = 'LensIcons';
  static const String _package = 'flutter_debug_tools';

  static const IconData close = IconData(0xf647, fontFamily: _family, fontPackage: _package);
  static const IconData delete = IconData(0xf696, fontFamily: _family, fontPackage: _package);
  static const IconData grid = IconData(0xf7c0, fontFamily: _family, fontPackage: _package);
  static const IconData ruler = IconData(0xf01e3, fontFamily: _family, fontPackage: _package);
  static const IconData sparkle = IconData(0xf596, fontFamily: _family, fontPackage: _package);
  static const IconData logs = IconData(0xf0023, fontFamily: _family, fontPackage: _package);
  static const IconData performance = IconData(0xf0354, fontFamily: _family, fontPackage: _package);
  static const IconData dropper = IconData(0xf659, fontFamily: _family, fontPackage: _package);
  static const IconData phone = IconData(0xf01d7, fontFamily: _family, fontPackage: _package);
  static const IconData signpost = IconData(0xf037f, fontFamily: _family, fontPackage: _package);
  static const IconData animation = IconData(0xf564, fontFamily: _family, fontPackage: _package);
  static const IconData network = IconData(0xf02c2, fontFamily: _family, fontPackage: _package);
  static const IconData search = IconData(0xf013d, fontFamily: _family, fontPackage: _package);
  static const IconData copy = IconData(0xf66c, fontFamily: _family, fontPackage: _package);
  static const IconData warning = IconData(0xf02a0, fontFamily: _family, fontPackage: _package);
  static const IconData terminal = IconData(0xf039c, fontFamily: _family, fontPackage: _package);
  static const IconData info = IconData(0xf815, fontFamily: _family, fontPackage: _package);
  static const IconData laptop = IconData(0xf841, fontFamily: _family, fontPackage: _package);
  static const IconData web = IconData(0xf83f, fontFamily: _family, fontPackage: _package);
  static const IconData arrowUp = IconData(0xf57e, fontFamily: _family, fontPackage: _package);
  static const IconData check = IconData(0xf636, fontFamily: _family, fontPackage: _package);
}
