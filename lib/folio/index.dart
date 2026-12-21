part of 'home.dart';

class _IndexDirectory extends StatefulWidget {
  const _IndexDirectory({
    required super.key,
    required this.apps,
    required this.favorites,
    required this.folders,
    required this.folderRow,
    required this.childrenFor,
    required this.sensitivity,
    required this.loopGroups,
    required this.buildItem,
  });

  final List<Entry> apps, favorites;
  final List<_Folder> folders;
  final List<Entry> Function(_Folder) childrenFor;
  final Widget Function(_Folder, bool, VoidCallback) folderRow;
  final double sensitivity;
  final bool loopGroups;
  final Widget Function(Entry) buildItem;

  @override
  State<_IndexDirectory> createState() => _IndexDirectoryState();
}

class _IndexDirectoryState extends State<_IndexDirectory>
    with SingleTickerProviderStateMixin {
  late final _accordion =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 210),
      )..addListener(() {
        setState(_group);
      });
  String? _opened, _closing;
  String _key(String? letter, _Folder folder) =>
      '${letter ?? "*"}:${folder.id}';
  double _extent(String? letter, _Folder folder) {
    final id = _key(letter, folder);
    final progress = Curves.easeOutCubic.transform(_accordion.value);
    return id == _opened
        ? progress
        : id == _closing
        ? 1 - progress
        : 0;
  }

  void _toggleFolder(String? letter, _Folder folder) {
    final id = _key(letter, folder);
    _closing = _opened;
    _opened = _opened == id ? null : id;
    _accordion.forward(from: 0);
  }

  final _scroll = ScrollController(keepScrollOffset: false);
  final _active = ValueNotifier(0);
  final _sections =
      <({String? letter, List<Entry> apps, double top, double height})>[];
  double _remainder = 0;
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    _group();
    _scroll.addListener(_trackScroll);
  }

  @override
  void didUpdateWidget(_IndexDirectory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.apps, widget.apps) ||
        !listEquals(oldWidget.folders, widget.folders) ||
        !listEquals(oldWidget.favorites, widget.favorites)) {
      _group();
    }
  }

  void _group() {
    _sections.clear();
    double top = 0;
    void add(String? letter, List<Entry> entries) {
      if (entries.isEmpty) return;
      double height = 17.0 + 44 * entries.length;
      for (final folder in entries.whereType<_Folder>()) {
        final n = widget.childrenFor(folder).length;
        height += 44 * (n == 0 ? 1 : n) * _extent(letter, folder);
      }
      _sections.add((letter: letter, apps: entries, top: top, height: height));
      top += height;
    }

    add(null, widget.favorites);
    final groups = <String, List<Entry>>{};
    for (final app in [...widget.folders, ...widget.apps]) {
      (groups[app.initial] ??= []).add(app);
    }
    for (final k in groups.keys.toList()..sort()) {
      add(k, groups[k]!);
    }
    _active.value = _sectionAt(_scroll.hasClients ? _scroll.offset : 0);
  }

  @override
  void dispose() {
    _accordion.dispose();
    _scroll.dispose();
    _active.dispose();
    super.dispose();
  }

  void resetProgress() {
    if (!mounted) return;
    _accordion.stop();
    _opened = null;
    _closing = null;
    _remainder = 0;
    _jumping = true;
    try {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } finally {
      _jumping = false;
    }
    _active.value = _sectionAt(0);
    setState(_group);
  }

  int _sectionAt(double offset) => _sections
      .lastIndexWhere((group) => group.top <= offset + .5)
      .clamp(0, _sections.length);

  void _select(int index, {int? crossed}) {
    final ticks = crossed ?? (index - _active.value).abs();
    if (ticks == 0) return;
    _active.value = index;
    // A single pointer update can cross several detents. Android maps
    // selectionClick to CLOCK_TICK and respects system haptic preferences.
    for (var i = 0; i < ticks; i++) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _trackScroll() {
    if (!_jumping && _scroll.hasClients && _sections.isNotEmpty) {
      _select(_sectionAt(_scroll.offset));
    }
  }

  void beginScrub() {
    _remainder = 0;
    if (_scroll.hasClients && _scroll.position.isScrollingNotifier.value) {
      _scroll.jumpTo(_scroll.offset);
    }
  }

  void scrub(double delta) {
    if (_sections.isEmpty || !_scroll.hasClients) return;
    _remainder += delta * widget.sensitivity;
    const step = 24.0;
    final steps = (_remainder / step).truncate();
    if (steps == 0) return;
    _remainder -= steps * step;
    if (widget.loopGroups && _sections.length > 1) {
      // Count the steps travelled, including a single tick across the seam.
      _jump((_active.value + steps) % _sections.length, crossed: steps.abs());
      return;
    }
    final target = (_active.value + steps).clamp(0, _sections.length - 1);
    if (target == 0 || target == _sections.length - 1) _remainder = 0;
    if (target != _active.value) _jump(target);
  }

  void _jump(int index, {int? crossed}) {
    if (!_scroll.hasClients) return;
    // The lazy list estimates maxScrollExtent from previously built rows.
    // Each section already knows its exact top, even across a wrap.
    _jumping = true;
    try {
      _scroll.jumpTo(_sections[index].top);
      _select(index, crossed: crossed);
    } finally {
      _jumping = false;
    }
  }

  void _pointAt(double y, double height) {
    if (height <= 0 || _sections.isEmpty) return;
    final index = (y / height * _sections.length).floor().clamp(
      0,
      _sections.length - 1,
    );
    if (index != _active.value) _jump(index, crossed: 1);
  }

  Widget _marker(int i, {bool rail = false, bool active = false}) {
    final letter = _sections[i].letter;
    final color = active
        ? Colors.white
        : rail
        ? ink
        : rose;
    final glyph = letter == null
        ? Semantics(
            label: 'Favorites',
            child: CustomPaint(
              size: Size.square(rail ? 15 : 20),
              painter: _Blossom(rail && !active ? sakura : color),
            ),
          )
        : txt(letter, rail ? (active ? 14 : 12) : 17, !rail, color);
    if (!active) return glyph;
    return Container(
      width: 23,
      height: 23,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: rose,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(13),
          bottomRight: Radius.circular(13),
          topRight: Radius.circular(3),
          bottomLeft: Radius.circular(3),
        ),
      ),
      child: glyph,
    );
  }

  Widget _section(BuildContext context, int i) => Column(
    children: [
      line(),
      gap(8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 29,
            height: 44,
            child: Align(alignment: Alignment.centerLeft, child: _marker(i)),
          ),
          Expanded(
            child: Column(
              children: [
                for (final app in _sections[i].apps)
                  if (app is _Folder) ...[
                    widget.folderRow(
                      app,
                      _opened == _key(_sections[i].letter, app),
                      () => _toggleFolder(_sections[i].letter, app),
                    ),
                    if (_extent(_sections[i].letter, app) > 0)
                      ClipRect(
                        child: Align(
                          alignment: Alignment.topCenter,
                          heightFactor: _extent(_sections[i].letter, app),
                          child: Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: Column(
                              children: [
                                if (widget.childrenFor(app).isEmpty)
                                  SizedBox(
                                    height: 44,
                                    child: Center(
                                      child: txt(
                                        context.strings.emptyFolder,
                                        14,
                                        true,
                                        rose,
                                      ),
                                    ),
                                  ),
                                ...widget
                                    .childrenFor(app)
                                    .map(widget.buildItem),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ] else
                    widget.buildItem(app),
              ],
            ),
          ),
        ],
      ),
      gap(8),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (_sections.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, constraints) {
              // Give even a one-app final group room to align with the top.
              final tail = (constraints.maxHeight - _sections.last.height)
                  .clamp(0.0, constraints.maxHeight);
              return ListView.custom(
                controller: _scroll,
                padding: EdgeInsets.only(bottom: tail),
                itemExtentBuilder: (i, _) =>
                    i < _sections.length ? _sections[i].height : null,
                childrenDelegate: _IndexRows(
                  _section,
                  _sections.length,
                  _sections.last.top + _sections.last.height,
                ),
              );
            },
          ),
        ),
        SizedBox(
          width: 26,
          child: LayoutBuilder(
            builder: (_, bounds) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onVerticalDragStart: (d) =>
                  _pointAt(d.localPosition.dy, bounds.maxHeight),
              onVerticalDragUpdate: (d) =>
                  _pointAt(d.localPosition.dy, bounds.maxHeight),
              child: ValueListenableBuilder(
                valueListenable: _active,
                builder: (_, active, child) => Column(
                  children: [
                    for (int i = 0; i < _sections.length; i++)
                      Expanded(
                        child: Semantics(
                          selected: i == active,
                          button: true,
                          child: tap(
                            () => _jump(i),
                            SizedBox.expand(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: _marker(
                                    i,
                                    rail: true,
                                    active: i == active,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IndexRows extends SliverChildBuilderDelegate {
  _IndexRows(IndexedWidgetBuilder builder, int count, this.height)
    : super(builder, childCount: count);
  final double height;
  @override
  double estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) => height;
}

class _Blossom extends CustomPainter {
  const _Blossom(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 20);
    final petal = Path()
      ..moveTo(0, -1.4)
      ..cubicTo(-2, -2, -5.6, -7, -1.7, -9.7)
      ..lineTo(0, -8)
      ..lineTo(1.7, -9.7)
      ..cubicTo(5.6, -7, 2, -2, 0, -1.4);
    final paint = Paint()..color = color;
    for (var i = 0; i < 5; i++) {
      canvas.drawPath(petal, paint);
      canvas.rotate(1.2566370614);
    }
    canvas.drawCircle(Offset.zero, 1.2, paint);
  }

  @override
  bool shouldRepaint(_Blossom old) => color != old.color;
}
