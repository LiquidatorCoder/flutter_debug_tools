import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Horizontally scrolling row of filter chips.
class LensChipRow extends StatelessWidget {
  const LensChipRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(spacing: 8, children: children),
      ),
    );
  }
}

/// Newest-first list that holds still while the user reads further down.
///
/// New items are added at the top. Once the user has scrolled, they are held
/// back behind a "3 new logs" button instead of pushing the content away.
class LensLiveList<T> extends StatefulWidget {
  const LensLiveList({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.empty,
    required this.newItemsLabel,
    required this.resetKey,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget empty;
  final String Function(int count) newItemsLabel;

  /// Shows the latest items again whenever this changes.
  final Object resetKey;

  @override
  State<LensLiveList<T>> createState() => _LensLiveListState<T>();
}

class _LensLiveListState<T> extends State<LensLiveList<T>> {
  static const double _holdAfter = 48;

  final ScrollController _controller = ScrollController();

  /// Items on screen while reading, or null while following.
  List<T>? _held;
  int _newCount = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(LensLiveList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey || widget.items.isEmpty) {
      _held = null;
      _newCount = 0;
      if (_controller.hasClients) {
        _controller.jumpTo(0);
      }
      return;
    }
    final List<T>? held = _held;
    if (held != null && held.isNotEmpty) {
      final int index = widget.items.indexOf(held.first);
      _newCount = index < 0 ? widget.items.length : index;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    final bool shouldHold = _controller.offset > _holdAfter;
    if (shouldHold && _held == null) {
      setState(() => _held = widget.items);
    } else if (!shouldHold && _held != null) {
      setState(() {
        _held = null;
        _newCount = 0;
      });
    }
  }

  void _showLatest() {
    setState(() {
      _held = null;
      _newCount = 0;
    });
    _controller.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final List<T> items = _held ?? widget.items;
    if (items.isEmpty) {
      return widget.empty;
    }
    return Stack(
      children: <Widget>[
        ListView.separated(
          controller: _controller,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(bottom: 16 + MediaQuery.viewPaddingOf(context).bottom),
          itemCount: items.length,
          separatorBuilder: (_, _) => const LensDivider(),
          itemBuilder: (BuildContext context, int index) =>
              widget.itemBuilder(context, items[index]),
        ),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: LensPresence(
              isVisible: _newCount > 0,
              offset: const Offset(0, -12),
              child: LensPressable(
                onTap: _showLatest,
                label: 'Show ${widget.newItemsLabel(_newCount)}',
                focusRadius: 20,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: LensColors.text,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(color: Color(0x80000000), blurRadius: 20, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(LensIcons.arrowUp, size: 14, color: LensColors.background),
                      const SizedBox(width: 6),
                      Text(
                        widget.newItemsLabel(_newCount),
                        style: LensText.label.copyWith(color: LensColors.background),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
