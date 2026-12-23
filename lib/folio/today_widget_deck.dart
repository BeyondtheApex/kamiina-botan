import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';
import 'package:launcher_widget_canvas/launcher_widget_canvas.dart';

/// Today owns the page stack. The canvas supplies the live pages and keeps
/// track of which one to edit on a long press.
class TodayWidgetDeck extends StatefulWidget {
  const TodayWidgetDeck({super.key, required this.pages});

  final CanvasPages pages;

  @override
  State<TodayWidgetDeck> createState() => _TodayWidgetDeckState();
}

class _TodayWidgetDeckState extends State<TodayWidgetDeck>
    with SingleTickerProviderStateMixin {
  late final _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 210),
  )..addListener(_tick);
  final _moving = ValueNotifier<Rect?>(null);
  Rect? _releaseBounds;
  int? _returningBehind;
  bool _cancelled = false;
  Offset _down = Offset.zero;
  late Rect _start;

  Size get _size => widget.pages.size;
  Rect get _rest => Offset.zero & _size;
  Rect get _upper => _moving.value ?? _rest;
  Rect get _lower => Rect.fromCenter(
    center: _rest.center,
    width: _upper.width,
    height: _upper.height,
  );

  @override
  void didUpdateWidget(TodayWidgetDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.pages, pages = widget.pages;
    if (!pages.enabled ||
        old.size != pages.size ||
        old.count != pages.count ||
        (old.index != pages.index && _returningBehind != old.index)) {
      _settle.stop();
      _moving.value = null;
      _returningBehind = null;
    }
  }

  @override
  void dispose() {
    _settle.dispose();
    _moving.dispose();
    super.dispose();
  }

  void _grab(DragDownDetails details) {
    // Stop on contact, before the gesture arena resolves horizontal intent.
    _settle.stop();
    _cancelled = false;
    _down = details.localPosition;
    _start = _returningBehind == null ? _upper : _lower;
  }

  void _drag(DragUpdateDetails details) {
    if (_moving.value == null || _returningBehind != null) {
      // The incoming page can be picked up while its predecessor slides under it.
      setState(() => _returningBehind = null);
    }
    final dx = details.localPosition.dx - _down.dx;
    // Pin the exact point grabbed on the card, including mid-animation.
    // Use the fixed viewport coordinate system, never the moving child's.
    final scale = ((_start.width - dx.abs()) / _size.width).clamp(.5, 1.0);
    final grip = (_down - _start.topLeft) / _start.width;
    final topLeft = _down + Offset(dx, 0) - grip * (_size.width * scale);
    _moving.value = topLeft & (_size * scale);
  }

  void _release({bool cancelled = false}) {
    if (_moving.value == null || _settle.isAnimating) return;
    final pages = widget.pages;
    if (!cancelled && _returningBehind == null && !_upper.overlaps(_lower)) {
      _returningBehind = pages.index;
      pages.select((pages.index + 1) % pages.count);
    }
    _releaseBounds = _upper;
    _settle.forward(from: 0);
  }

  void _tick() {
    if (_settle.isCompleted) {
      _moving.value = null;
      setState(() => _returningBehind = null);
      return;
    }
    _moving.value = Rect.lerp(
      _releaseBounds,
      _rest,
      Curves.easeOutCubic.transform(_settle.value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    final front = pages.index;
    final back = _returningBehind ?? (front + 1) % pages.count;
    final enabled = pages.enabled;

    Widget card(int index, Widget page) {
      final moving = index == (_returningBehind ?? front);
      return AnimatedBuilder(
        animation: index == front || index == back
            ? _moving
            : const AlwaysStoppedAnimation<double>(0),
        child: ExcludeSemantics(
          excluding: index != front,
          child: IgnorePointer(ignoring: index != front, child: page),
        ),
        builder: (_, child) {
          final bounds = moving ? _upper : _lower;
          final overlap = index != front && _moving.value != null
              ? bounds.intersect(moving ? _lower : _upper)
              : Rect.zero;
          return ClipPath(
            clipBehavior: overlap.isEmpty ? Clip.none : Clip.hardEdge,
            clipper: _CardOverlap(overlap),
            child: Transform.translate(
              offset: bounds.topLeft,
              child: Transform.scale(
                alignment: Alignment.topLeft,
                scale: bounds.width / _size.width,
                child: child,
              ),
            ),
          );
        },
      );
    }

    // Keep vertical scrolling and long press with Today and the canvas.
    return Listener(
      onPointerCancel: (_) => _cancelled = true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragDown: enabled ? _grab : null,
        onHorizontalDragUpdate: enabled ? _drag : null,
        onHorizontalDragEnd: enabled
            ? (_) => _release(cancelled: _cancelled)
            : null,
        onHorizontalDragCancel: enabled
            ? () => _release(cancelled: true)
            : null,
        child: ClipRect(
          child: pages.stack(
            visible: [if (_moving.value != null) back, front],
            wrap: card,
          ),
        ),
      ),
    );
  }
}

// A transparent front page must still hide the widgets directly beneath it.
class _CardOverlap extends CustomClipper<Path> {
  const _CardOverlap(this.overlap);
  final Rect overlap;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addRect(overlap);

  @override
  bool shouldReclip(_CardOverlap old) => overlap != old.overlap;
}
