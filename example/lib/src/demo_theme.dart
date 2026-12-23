import 'package:flutter/material.dart';

ThemeData demoTheme(Brightness brightness) {
  final ColorScheme colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFFE24A79),
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: colors,
    fontFamily: 'packages/flutter_debug_tools/DMSans',
    scaffoldBackgroundColor: colors.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}

/// Scrolling page body that stays readable on wide windows.
class DemoList extends StatelessWidget {
  const DemoList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets insets = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double side = ((constraints.maxWidth - 640) / 2).clamp(16.0, double.infinity);
        return ListView(
          padding: EdgeInsets.fromLTRB(
            side + insets.left,
            8,
            side + insets.right,
            32 + insets.bottom,
          ),
          children: children,
        );
      },
    );
  }
}

/// Says which tool to open and what to look for.
class DemoHint extends StatelessWidget {
  const DemoHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: colors.onSecondaryContainer, height: 1.4),
      ),
    );
  }
}

/// Section title above a group of content.
class DemoHeading extends StatelessWidget {
  const DemoHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
