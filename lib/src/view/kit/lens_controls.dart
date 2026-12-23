import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Tappable area with press feedback, a focus ring and button semantics.
class LensPressable extends StatefulWidget {
  const LensPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.label,
    this.isSelected,
    this.isToggled,
    this.pressedScale = 0.97,
    this.focusRadius = 16,
  });

  final Widget child;
  final VoidCallback onTap;

  /// Spoken by screen readers instead of the visible content.
  final String? label;
  final bool? isSelected;
  final bool? isToggled;
  final double pressedScale;
  final double focusRadius;

  @override
  State<LensPressable> createState() => _LensPressableState();
}

class _LensPressableState extends State<LensPressable> {
  bool _isPressed = false;
  bool _isFocused = false;

  void _setPressed(bool value) {
    if (_isPressed != value) {
      setState(() => _isPressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isReduced = LensMotion.isReduced(context);
    return Semantics(
      container: true,
      enabled: true,
      button: true,
      label: widget.label,
      selected: widget.isSelected,
      toggled: widget.isToggled,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (bool value) => setState(() => _isFocused = value),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _isPressed && !isReduced ? widget.pressedScale : 1,
            duration: LensMotion.press,
            curve: Curves.easeOut,
            child: AnimatedOpacity(
              opacity: _isPressed ? 0.8 : 1,
              duration: LensMotion.press,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.focusRadius),
                  border: _isFocused ? Border.all(color: LensColors.blue, width: 2) : null,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon button with a 44 px touch target.
class LensIconButton extends StatelessWidget {
  const LensIconButton({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LensPressable(
      label: label,
      onTap: onTap,
      pressedScale: 0.92,
      focusRadius: 22,
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: LensColors.fillStrong),
            child: Icon(icon, size: 18, color: LensColors.text),
          ),
        ),
      ),
    );
  }
}

/// Small text button used in headers and cards.
class LensTextButton extends StatelessWidget {
  const LensTextButton({super.key, required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LensPressable(
      label: label,
      onTap: onTap,
      focusRadius: 22,
      child: SizedBox(
        height: 44,
        child: Center(
          widthFactor: 1,
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: LensColors.fillStrong,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 14, color: LensColors.text),
                  const SizedBox(width: 6),
                ],
                Text(label, style: LensText.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter chip with an optional count.
class LensChip extends StatelessWidget {
  const LensChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.count,
    this.color = LensColors.text,
  });

  final String label;
  final int? count;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LensPressable(
      label: count == null ? label : '$label, $count',
      isSelected: isSelected,
      onTap: onTap,
      focusRadius: 22,
      child: SizedBox(
        height: 44,
        child: Center(
          widthFactor: 1,
          child: AnimatedContainer(
            duration: LensMotion.quick,
            curve: Curves.easeOut,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: isSelected ? color.withValues(alpha: 0.16) : LensColors.fill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? color.withValues(alpha: 0.55) : LensColors.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: LensText.label.copyWith(color: isSelected ? color : LensColors.textMuted),
                ),
                if (count != null) ...<Widget>[
                  const SizedBox(width: 6),
                  Text(
                    count! > 999 ? '999+' : '$count',
                    style: LensText.caption.copyWith(
                      color: isSelected ? color : LensColors.textFaint,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// On/off switch. The surrounding row provides the label and the tap.
class LensSwitch extends StatelessWidget {
  const LensSwitch({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: LensMotion.quick,
      curve: Curves.easeOut,
      width: 46,
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? LensColors.pink : LensColors.fillStrong,
        borderRadius: BorderRadius.circular(14),
      ),
      child: AnimatedAlign(
        duration: LensMotion.quick,
        curve: LensMotion.easeOut,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: const SizedBox.square(
          dimension: 22,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFFFFFF),
              boxShadow: <BoxShadow>[
                BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal slider with discrete [step]s.
class LensSlider extends StatefulWidget {
  const LensSlider({
    super.key,
    required this.label,
    required this.format,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String label;

  /// Turns a value into the text that screen readers announce.
  final String Function(double value) format;
  final double value;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;

  @override
  State<LensSlider> createState() => _LensSliderState();
}

class _LensSliderState extends State<LensSlider> {
  static const double _thumb = 22;
  bool _isDragging = false;
  bool _isFocused = false;

  double get _fraction => ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  double _snap(double value) {
    final double steps = ((value - widget.min) / widget.step).roundToDouble();
    return (widget.min + steps * widget.step).clamp(widget.min, widget.max);
  }

  void _emit(double value) {
    final double next = _snap(value);
    if ((next - widget.value).abs() > widget.step / 1000) {
      widget.onChanged(next);
    }
  }

  void _emitAt(double dx, double width) {
    final double fraction = ((dx - _thumb / 2) / (width - _thumb)).clamp(0.0, 1.0);
    _emit(widget.min + fraction * (widget.max - widget.min));
  }

  void _nudge(int direction) => _emit(widget.value + direction * widget.step);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: widget.format(widget.value),
      increasedValue: widget.format(_snap(widget.value + widget.step)),
      decreasedValue: widget.format(_snap(widget.value - widget.step)),
      onIncrease: () => _nudge(1),
      onDecrease: () => _nudge(-1),
      child: Focus(
        onFocusChange: (bool value) => setState(() => _isFocused = value),
        onKeyEvent: (FocusNode node, KeyEvent event) {
          if (event is KeyUpEvent) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _nudge(1);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _nudge(-1);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: (TapUpDetails details) => _emitAt(details.localPosition.dx, width),
              onHorizontalDragStart: (DragStartDetails details) {
                setState(() => _isDragging = true);
                _emitAt(details.localPosition.dx, width);
              },
              onHorizontalDragUpdate: (DragUpdateDetails details) =>
                  _emitAt(details.localPosition.dx, width),
              onHorizontalDragEnd: (_) => setState(() => _isDragging = false),
              onHorizontalDragCancel: () => setState(() => _isDragging = false),
              child: SizedBox(
                height: 36,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: _isDragging || _isFocused ? 1 : 0),
                  duration: LensMotion.press,
                  builder: (BuildContext context, double emphasis, _) {
                    return CustomPaint(
                      size: Size(width, 36),
                      painter: _SliderPainter(fraction: _fraction, emphasis: emphasis),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter({required this.fraction, required this.emphasis});

  final double fraction;
  final double emphasis;

  @override
  void paint(Canvas canvas, Size size) {
    const double thumb = _LensSliderState._thumb;
    final double y = size.height / 2;
    final double x = thumb / 2 + fraction * (size.width - thumb);
    final RRect track = RRect.fromLTRBR(0, y - 2, size.width, y + 2, const Radius.circular(2));
    final RRect active = RRect.fromLTRBR(0, y - 2, x, y + 2, const Radius.circular(2));
    canvas
      ..drawRRect(track, Paint()..color = LensColors.fillStrong)
      ..drawRRect(active, Paint()..color = LensColors.pink);
    if (emphasis > 0) {
      canvas.drawCircle(
        Offset(x, y),
        thumb / 2 + 6 * emphasis,
        Paint()..color = LensColors.pink.withValues(alpha: 0.25 * emphasis),
      );
    }
    canvas.drawCircle(Offset(x, y), thumb / 2 - 2, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.emphasis != emphasis;
}

/// Single-line filter field with a clear button.
class LensSearchField extends StatefulWidget {
  const LensSearchField({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<LensSearchField> createState() => _LensSearchFieldState();
}

class _LensSearchFieldState extends State<LensSearchField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'FlutterLens search');

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _lastText = '';

  void _onChanged() {
    if (_controller.text == _lastText) {
      return;
    }
    setState(() => _lastText = _controller.text);
    widget.onChanged(_lastText.trim());
  }

  void _onFocusChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _focusNode.requestFocus,
      child: AnimatedContainer(
        duration: LensMotion.quick,
        height: 44,
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: LensColors.fill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _focusNode.hasFocus ? LensColors.lineStrong : LensColors.line),
        ),
        child: Row(
          children: <Widget>[
            const Icon(LensIcons.search, size: 18, color: LensColors.textFaint),
            const SizedBox(width: 10),
            Expanded(
              child: Stack(
                alignment: Alignment.centerLeft,
                children: <Widget>[
                  if (_lastText.isEmpty)
                    ExcludeSemantics(
                      child: Text(
                        widget.hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LensText.body.copyWith(color: LensColors.textFaint),
                      ),
                    ),
                  Semantics(
                    label: widget.hint,
                    child: EditableText(
                      controller: _controller,
                      focusNode: _focusNode,
                      style: LensText.body.copyWith(color: LensColors.text),
                      cursorColor: LensColors.pink,
                      backgroundCursorColor: LensColors.fillStrong,
                      selectionColor: LensColors.pink.withValues(alpha: 0.35),
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.search,
                      keyboardAppearance: Brightness.dark,
                      onSubmitted: (_) => _focusNode.unfocus(),
                      onTapOutside: (_) => _focusNode.unfocus(),
                    ),
                  ),
                ],
              ),
            ),
            if (_lastText.isNotEmpty)
              LensPressable(
                label: 'Clear search',
                onTap: _controller.clear,
                child: const SizedBox.square(
                  dimension: 42,
                  child: Icon(LensIcons.close, size: 16, color: LensColors.textMuted),
                ),
              )
            else
              const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}

/// Rounded surface that groups related content.
class LensCard extends StatelessWidget {
  const LensCard({super.key, required this.child, this.title, this.action, this.padding});

  final String? title;
  final Widget? action;
  final EdgeInsets? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 14),
            child: SizedBox(
              height: 44,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Semantics(header: true, child: Text(title!, style: LensText.heading)),
                  ),
                  ?action,
                ],
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: LensColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: LensColors.line),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
          ),
        ),
      ],
    );
  }
}

/// Hairline between rows of a [LensCard].
class LensDivider extends StatelessWidget {
  const LensDivider({super.key, this.indent = 16});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: const SizedBox(
        width: double.infinity,
        height: 1,
        child: ColoredBox(color: LensColors.line),
      ),
    );
  }
}

/// Centered message for empty lists.
class LensEmptyState extends StatelessWidget {
  const LensEmptyState({super.key, required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 32, color: LensColors.textFaint),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: LensText.heading),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: LensText.body),
          ],
        ),
      ),
    );
  }
}

/// `HH:mm:ss.mmm`, the format used for every timestamp in FlutterLens.
String formatLensTime(DateTime time) {
  String pad(int value, int width) => value.toString().padLeft(width, '0');
  return '${pad(time.hour, 2)}:${pad(time.minute, 2)}:${pad(time.second, 2)}'
      '.${pad(time.millisecond, 3)}';
}

/// `#RRGGBB` for [color].
String formatLensHex(Color color) {
  final int rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
