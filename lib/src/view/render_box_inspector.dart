import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Lets the user tap any element of [child] to see its size and spacing.
///
/// Always stays in the tree. While disabled it does not touch input.
class RenderBoxInspector extends StatefulWidget {
  const RenderBoxInspector({
    super.key,
    required this.isEnabled,
    required this.onClose,
    required this.child,
  });

  final bool isEnabled;
  final VoidCallback onClose;
  final Widget child;

  @override
  State<RenderBoxInspector> createState() => _RenderBoxInspectorState();
}

class _RenderBoxInspectorState extends State<RenderBoxInspector> {
  /// Taps this close together walk up the tree instead of starting over.
  static const double _sameSpot = 12;

  final GlobalKey _appKey = GlobalKey(debugLabel: 'FlutterLens inspector');

  BoxInspection? _selection;
  Offset? _pointerDown;
  Offset? _lastTap;
  int _depth = 0;
  bool _isDragging = false;

  @override
  void didUpdateWidget(RenderBoxInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isEnabled && oldWidget.isEnabled) {
      _selection = null;
      _lastTap = null;
      _depth = 0;
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointerDown = event.position;
    _isDragging = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final Offset? start = _pointerDown;
    if (start == null) {
      return;
    }
    if (!_isDragging && (event.position - start).distance < _sameSpot) {
      return;
    }
    _isDragging = true;
    _lastTap = null;
    _select(event.position, depth: 0);
  }

  void _onPointerUp(PointerUpEvent event) {
    if (_isDragging) {
      return;
    }
    final Offset? last = _lastTap;
    final bool isSameSpot = last != null && (event.position - last).distance < _sameSpot;
    _lastTap = event.position;
    _select(event.position, depth: isSameSpot ? _depth + 1 : 0);
  }

  void _select(Offset position, {required int depth}) {
    final RenderObject? root = _appKey.currentContext?.findRenderObject();
    if (root is! RenderAbsorbPointer) {
      return;
    }
    final BoxInspection? next = BoxInspection.at(root, position, depth: depth);
    setState(() {
      _selection = next;
      _depth = next?.depth ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = widget.isEnabled;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Listener(
          behavior: isEnabled ? HitTestBehavior.opaque : HitTestBehavior.deferToChild,
          onPointerDown: isEnabled ? _onPointerDown : null,
          onPointerMove: isEnabled ? _onPointerMove : null,
          onPointerUp: isEnabled ? _onPointerUp : null,
          child: AbsorbPointer(key: _appKey, absorbing: isEnabled, child: widget.child),
        ),
        if (isEnabled)
          LensEnvironment(
            child: _InspectorOverlay(selection: _selection, onClose: widget.onClose),
          ),
      ],
    );
  }
}

/// Measurements of one render box, copied so they stay valid when the app
/// rebuilds or navigates away.
@immutable
class BoxInspection {
  const BoxInspection({
    required this.rect,
    required this.size,
    required this.containerRect,
    required this.constraints,
    required this.depth,
    this.widgetChain = const <String>[],
    this.textStyle,
  });

  /// Bounds on screen.
  final Rect rect;

  /// Laid-out size, before any transform.
  final Size size;

  /// Bounds of the closest larger ancestor.
  final Rect? containerRect;
  final BoxConstraints constraints;

  /// 0 for the innermost element at the tapped point.
  final int depth;

  /// Widget types from the element outwards. Only known in debug builds.
  final List<String> widgetChain;

  /// Style of the element's text, if it is text.
  final String? textStyle;

  /// Space between the element and its container.
  EdgeInsets? get spacing {
    final Rect? container = containerRect;
    if (container == null) {
      return null;
    }
    return EdgeInsets.fromLTRB(
      rect.left - container.left,
      rect.top - container.top,
      container.right - rect.right,
      container.bottom - rect.bottom,
    );
  }

  /// Measures the element at the global [position] below [root].
  ///
  /// Each step of [depth] selects the next larger element. It wraps around.
  static BoxInspection? at(RenderAbsorbPointer root, Offset position, {int depth = 0}) {
    final RenderBox? app = root.child;
    if (app == null || !app.hasSize) {
      return null;
    }
    final BoxHitTestResult result = BoxHitTestResult();
    app.hitTest(result, position: app.globalToLocal(position));

    // Many widgets add boxes of the same size. Keep the innermost of each.
    final List<RenderBox> boxes = <RenderBox>[];
    for (final HitTestEntry entry in result.path) {
      final HitTestTarget target = entry.target;
      if (target is RenderBox &&
          target.attached &&
          target.hasSize &&
          (boxes.isEmpty || boxes.last.size != target.size)) {
        boxes.add(target);
      }
    }
    if (boxes.isEmpty) {
      return null;
    }

    final int index = depth % boxes.length;
    final RenderBox box = boxes[index];
    final Rect rect = _globalRect(box);
    Rect? container;
    for (final RenderBox candidate in boxes.skip(index + 1)) {
      final Rect candidateRect = _globalRect(candidate);
      if (candidateRect.width >= rect.width && candidateRect.height >= rect.height) {
        container = candidateRect;
        break;
      }
    }
    return BoxInspection(
      rect: rect,
      size: box.size,
      containerRect: container,
      constraints: box.constraints,
      depth: index,
      widgetChain: _describeWidgets(box),
      textStyle: _describeText(box),
    );
  }

  static Rect _globalRect(RenderBox box) =>
      MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

  static List<String> _describeWidgets(RenderBox box) {
    final Object? creator = kDebugMode ? box.debugCreator : null;
    if (creator is! DebugCreator || !creator.element.mounted) {
      return const <String>[];
    }
    // Private and generic types are framework plumbing that says little about
    // which widget to look for in the code.
    final List<String> names = <String>[];
    bool visit(Element element) {
      final String name = '${element.widget.runtimeType}';
      if (!name.startsWith('_') && !name.contains('<') && !names.contains(name)) {
        names.add(name);
      }
      return names.length < 3;
    }

    if (visit(creator.element)) {
      creator.element.visitAncestorElements(visit);
    }
    return names;
  }

  static String? _describeText(RenderBox box) {
    if (box is! RenderParagraph) {
      return null;
    }
    final TextStyle? style = box.text.style;
    if (style == null) {
      return null;
    }
    return <String>[
      if (style.fontSize != null) '${_number(style.fontSize!)} px',
      if (style.fontWeight != null) 'w${style.fontWeight!.value}',
      if (style.color != null) formatLensHex(style.color!),
      if (style.fontFamily != null) style.fontFamily!.split('/').last,
    ].join(' · ');
  }
}

/// Up to one decimal, without a trailing `.0`.
String _number(double value) {
  if (!value.isFinite) {
    return '∞';
  }
  final String text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

class _InspectorOverlay extends StatelessWidget {
  const _InspectorOverlay({required this.selection, required this.onClose});

  static const double _cardWidth = 264;

  final BoxInspection? selection;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final BoxInspection? selection = this.selection;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (selection != null) ...<Widget>[
          IgnorePointer(
            child: TweenAnimationBuilder<Rect?>(
              tween: RectTween(end: selection.rect),
              duration: LensMotion.isReduced(context) ? Duration.zero : LensMotion.quick,
              curve: LensMotion.easeOut,
              builder: (BuildContext context, Rect? rect, _) => CustomPaint(
                painter: _SelectionPainter(rect: rect!, container: selection.containerRect),
              ),
            ),
          ),
          IgnorePointer(
            child: CustomSingleChildLayout(
              delegate: _CardLayout(
                anchor: selection.containerRect ?? selection.rect,
                target: selection.rect,
                padding: MediaQuery.viewPaddingOf(context),
              ),
              child: _InspectionCard(selection: selection),
            ),
          ),
        ],
        LensModeBar(
          icon: LensIcons.ruler,
          text: selection == null
              ? 'Tap an element to measure it'
              : 'Tap again to select what is around it',
          actionLabel: 'Done',
          onAction: onClose,
        ),
      ],
    );
  }
}

class _CardLayout extends SingleChildLayoutDelegate {
  const _CardLayout({required this.anchor, required this.target, required this.padding});

  static const double _gap = 10;
  static const double _modeBarHeight = 88;

  final Rect anchor;
  final Rect target;
  final EdgeInsets padding;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: _InspectorOverlay._cardWidth.clamp(0, constraints.maxWidth - 24));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double top = padding.top + 12;
    final double bottom = size.height - padding.bottom - _modeBarHeight;
    final double left = target.left.clamp(12.0, _atLeast(size.width - childSize.width - 12, 12));
    double y = bottom - childSize.height;
    for (final Rect rect in <Rect>[anchor, target]) {
      if (rect.bottom + _gap + childSize.height <= bottom) {
        y = rect.bottom + _gap;
        break;
      }
      if (rect.top - _gap - childSize.height >= top) {
        y = rect.top - _gap - childSize.height;
        break;
      }
    }
    return Offset(left, y.clamp(top, _atLeast(bottom, top)));
  }

  static double _atLeast(double value, double minimum) => value < minimum ? minimum : value;

  @override
  bool shouldRelayout(_CardLayout oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.target != target ||
      oldDelegate.padding != padding;
}

class _InspectionCard extends StatelessWidget {
  const _InspectionCard({required this.selection});

  final BoxInspection selection;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets? spacing = selection.spacing;
    final BoxConstraints constraints = selection.constraints;
    String range(double min, double max) =>
        min == max ? _number(min) : '${_number(min)}–${_number(max)}';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: LensColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LensColors.lineStrong),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${_number(selection.size.width)} × ${_number(selection.size.height)}',
            style: LensText.title,
          ),
          if (selection.widgetChain.isNotEmpty)
            Text(
              selection.widgetChain.join(' ‹ '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: LensText.caption.copyWith(color: LensColors.orange),
            ),
          const SizedBox(height: 6),
          _Measure(
            'Position',
            'x ${_number(selection.rect.left)}, y ${_number(selection.rect.top)}',
          ),
          if (spacing != null)
            _Measure(
              'Spacing',
              'L ${_number(spacing.left)}  T ${_number(spacing.top)}  '
                  'R ${_number(spacing.right)}  B ${_number(spacing.bottom)}',
            ),
          _Measure(
            'Constraints',
            'w ${range(constraints.minWidth, constraints.maxWidth)}, '
                'h ${range(constraints.minHeight, constraints.maxHeight)}',
          ),
          if (selection.textStyle != null) _Measure('Text', selection.textStyle!),
        ],
      ),
    );
  }
}

class _Measure extends StatelessWidget {
  const _Measure(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 74, child: Text(label, style: LensText.caption)),
          Expanded(
            child: Text(value, style: LensText.caption.copyWith(color: LensColors.text)),
          ),
        ],
      ),
    );
  }
}

class _SelectionPainter extends CustomPainter {
  const _SelectionPainter({required this.rect, required this.container});

  final Rect rect;
  final Rect? container;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect? container = this.container;
    if (container != null) {
      canvas
        ..drawPath(
          Path.combine(PathOperation.difference, Path()..addRect(container), Path()..addRect(rect)),
          Paint()..color = LensColors.blue.withValues(alpha: 0.18),
        )
        ..drawRect(container, _stroke(LensColors.blue));
    }
    canvas
      ..drawRect(rect, Paint()..color = LensColors.orange.withValues(alpha: 0.22))
      ..drawRect(rect, _stroke(LensColors.orange, width: 1.5));
  }

  static Paint _stroke(Color color, {double width = 1}) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
  }

  @override
  bool shouldRepaint(_SelectionPainter oldDelegate) =>
      oldDelegate.rect != rect || oldDelegate.container != container;
}
