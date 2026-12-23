import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Label with the name of the route on top.
class DebugScreenDetailsWidget extends StatelessWidget {
  const DebugScreenDetailsWidget({super.key, required this.screenName});

  /// Null until a `DebugNavigatorObserver` reports a route.
  final String? screenName;

  @override
  Widget build(BuildContext context) {
    final String? name = screenName;
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomLeft,
          // Its own node, or the label would cover the whole screen for assistive
          // technology.
          child: Semantics(
            container: true,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: LensColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: LensColors.lineStrong),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    name == null ? LensIcons.warning : LensIcons.signpost,
                    size: 14,
                    color: LensColors.orange,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      name ?? 'No route yet. Is DebugNavigatorObserver added?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LensText.label.copyWith(
                        color: name == null ? LensColors.textMuted : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
