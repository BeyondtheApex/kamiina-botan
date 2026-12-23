part of 'home.dart';

extension Pages on _HomeState {
  Widget cover(DateTime now) {
    final h = DateFormat(h12 ? 'hh' : 'HH', 'en').format(now);
    final appsHere = selected.take(4).toList();
    return Stack(
      children: [
        Positioned(
          left: 29,
          top: 44,
          right: 76,
          child: Row(
            children: [
              if (copy[0].isNotEmpty) Flexible(child: txt(copy[0], 13)),
              if (copy[0].isNotEmpty && copy[1].isNotEmpty) ...[
                const SizedBox(width: 12),
                SizedBox(width: 48, child: line()),
                const SizedBox(width: 12),
              ],
              if (copy[1].isNotEmpty) Flexible(child: txt(copy[1], 13)),
            ],
          ),
        ),
        Positioned(
          right: 49,
          top: 36,
          height: 219,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topRight,
            child: RotatedBox(quarterTurns: 1, child: txt(copy[3], 12)),
          ),
        ),
        Positioned(
          left: 22,
          top: 77,
          width: 303,
          height: 108,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: () {
              HapticFeedback.lightImpact();
              go(PageId.edition);
            },
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: h),
                      TextSpan(
                        text: ':',
                        style: TextStyle(
                          color: rose,
                          fontStyle: FontStyle.normal,
                        ),
                      ),
                      TextSpan(text: DateFormat('mm', 'en').format(now)),
                      if (h12)
                        TextSpan(
                          text: now.hour < 12 ? ' am' : ' pm',
                          style: const TextStyle(
                            fontSize: 20,
                            letterSpacing: 0,
                          ),
                        ),
                    ],
                  ),
                  locale: WidgetsBinding.instance.platformDispatcher.locale,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 99,
                    height: 1,
                    letterSpacing: -5,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 31,
          top: 195,
          child: txt(DateFormat('EEEE, MMMM d', 'en').format(now), 19, true),
        ),
        Positioned(left: 22, right: 72, top: 246, height: 52, child: music()),
        ...coverFooter(appsHere),
      ],
    );
  }

  Widget shortcut(Entry app, int i, {required bool centered}) {
    final name = app.launcherLabel(context.strings);
    return Semantics(
      label: name,
      button: true,
      excludeSemantics: true,
      child: appGesture(
        app,
        Row(
          mainAxisAlignment: centered
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            SizedBox(
              width: centered ? 20 : 24,
              child: txt(const ['i', 'ii', 'iii', 'iv'][i], 15, true, rose),
            ),
            Flexible(child: txt(name, centered ? 16 : 17)),
          ],
        ),
      ),
    );
  }

  Widget coverIndex({required bool compact}) {
    return Semantics(
      label: 'Index',
      button: true,
      excludeSemantics: true,
      child: tap(
        () => go(PageId.drawer),
        Row(
          children: [
            if (compact) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 245),
                child: txt(copy[2], 22, true),
              ),
              const SizedBox(width: 14),
              Expanded(child: line()),
              const SizedBox(width: 12),
              txt('Index', 16, true),
            ] else
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 188,
                    child: Text(
                      copy[2].isEmpty ? 'Index' : copy[2],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 26,
                        fontStyle: FontStyle.italic,
                        height: 1.18,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 5),
            Icon(Icons.north_east, size: 17, color: rose),
          ],
        ),
      ),
    );
  }

  List<Widget> coverFooter(List<Entry> apps) {
    final credit = pageHeight - bottom.clamp(20, 35) - (showCredit ? 12 : 0);
    final vertical = layout == _ShortcutLayout.vertical;
    final start = vertical ? 741.0 : credit - 96;
    final compact = layout != _ShortcutLayout.row && apps.isNotEmpty;
    return [
      if (compact) ...[
        Positioned(
          left: 26,
          right: 24,
          top: 680,
          height: start - 680,
          child: coverIndex(compact: true),
        ),
        Positioned(
          left: vertical ? 160 : 170,
          right: 12,
          top: start,
          height: credit - start,
          child: vertical
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, app) in apps.indexed)
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: shortcut(app, i, centered: true),
                        ),
                      ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 0; i < apps.length; i += 2)
                      SizedBox(
                        height: 48,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: shortcut(apps[i], i, centered: false),
                            ),
                            if (i + 1 < apps.length)
                              Expanded(
                                child: shortcut(
                                  apps[i + 1],
                                  i + 1,
                                  centered: false,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ] else ...[
        if (apps.isNotEmpty)
          Positioned(
            left: 12,
            right: 12,
            top: 679.2,
            height: 64.5,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, app) in apps.indexed)
                  Expanded(child: shortcut(app, i, centered: true)),
              ],
            ),
          ),
        Positioned(
          left: 170,
          right: 24,
          top: 747,
          height: credit - 747,
          child: coverIndex(compact: false),
        ),
      ],
      if (showCredit)
        Positioned(
          left: 169,
          right: 10,
          top: credit,
          child: txt('© 塀（秋田書店）／上伊那ぼたん製作委員会', 8),
        ),
    ];
  }

  Widget cap(String number, {bool index = false}) => Row(
    children: [
      action(index ? '←  Index' : '←  Home', back),
      const SizedBox(width: 10),
      Expanded(child: line()),
      const SizedBox(width: 12),
      txt('01 / $number', 13, true, rose),
    ],
  );
  Widget overlay(Framing f, PageId page, Widget panel, {required bool shown}) {
    final switching = shown && f.switching;
    final rect = switching
        ? f.sharedPanel
        : switch (page) {
            PageId.drawer => Rect.fromLTWH(
              shown ? f.drawerPanel.left : 0,
              0,
              f.drawerWidth,
              pageHeight,
            ),
            PageId.search => f.searchPanel,
            _ => Rect.fromLTWH(0, f.edition, 400, pageHeight - 186.4),
          };
    final top = (inset + 2).clamp(32.0, 64.0);
    return Positioned.fromRect(
      key: ValueKey(page),
      rect: rect,
      child: LauncherPanelHost(
        visible: shown,
        child: ClipRect(
          child: Opacity(
            opacity: switching
                ? (2 * f.mix - 1).abs()
                : ((p - .18) / .82).clamp(0, 1),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                25,
                page == PageId.edition ? 0 : top,
                page == PageId.drawer ? 12 : 25,
                page == PageId.search ? 0 : bottom.clamp(20, 38),
              ),
              child: IgnorePointer(ignoring: switching, child: panel),
            ),
          ),
        ),
      ),
    );
  }

  Widget item(Entry app, {bool search = false}) => appGesture(
    app,
    SizedBox(
      height: search ? 51 : 44,
      child: Row(
        children: [
          if (icons) ...[AppIcon(app, size: 19), const SizedBox(width: 8)],
          Expanded(
            child: txt(app.launcherLabel(context.strings), search ? 21 : 18),
          ),
          if (search) txt('↗', 16),
        ],
      ),
    ),
  );
  Widget indexPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        cap('A'),
        gap(9),
        title('Index', 49),
        gap(18),
        Expanded(
          child: _IndexDirectory(
            key: directory,
            apps: apps
                .where((a) => !library.outsideIndex.contains(a.id))
                .toList(),
            favorites: library.contents(apps),
            folders: library.folders
                .where((f) => !library.outsideIndex.contains(f.id))
                .toList(),
            folderRow: folderRow,
            childrenFor: (folder) => library.contents(apps, folder),
            sensitivity: indexSensitivity,
            loopGroups: loopGroups,
            buildItem: (entry) => item(entry),
          ),
        ),
        line(),
        row([
          action('⌕  Search', () {
            fromIndex.value = true;
            go(PageId.search);
          }),
          action(
            icons ? 'Text only' : '⊞  Icons',
            () => change(() => icons = !icons),
          ),
        ]),
      ],
    );
  }

  List<Entry> _matches(String term) {
    if (term.isNotEmpty) {
      return lookup(apps, term)..addAll(lookup(library.folders, term));
    }
    final entries = recent
        .map((id) => apps.where((a) => a.id == id).firstOrNull)
        .whereType<Entry>()
        .toList();
    return entries.isEmpty ? selected : entries;
  }

  void _toggleSearchFolder(_Folder folder) {
    openSearchFolder.value = openSearchFolder.value == folder.id
        ? null
        : folder.id;
  }

  Widget _searchRow(Entry entry) {
    if (entry is! _Folder) return item(entry, search: true);
    return PanelListenableBuilder(
      key: ValueKey(entry.id),
      listenable: openSearchFolder,
      builder: (_, _) {
        final open = openSearchFolder.value == entry.id;
        return Column(
          children: [
            folderRow(entry, open, () => _toggleSearchFolder(entry)),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: open ? folderContents(entry) : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }

  Widget searchPage() {
    Widget field({required bool clearable}) => TextField(
      controller: input,
      focusNode: focus,
      onSubmitted: (text) {
        // IMEs can submit the final edit before the next frame.
        final first = _matches(text.trim()).firstOrNull;
        if (first is _Folder) {
          _toggleSearchFolder(first);
        } else if (first != null) {
          launch(first);
        }
      },
      style: TextStyle(fontSize: 21, color: ink, fontFamily: 'serif'),
      decoration: InputDecoration(
        hintText: lang.menu.findApp,
        prefixIcon: const Icon(Icons.search, size: 22),
        suffixIcon: clearable
            ? IconButton(icon: const Icon(Icons.close), onPressed: input.clear)
            : null,
      ),
    );
    late final empty = field(clearable: false);
    late final filled = field(clearable: true);
    // Different prefixes can produce the same ordered matches. Keep only
    // this panel's last result, invalidated on a directory or settings update.
    List<Entry>? previous;
    String? lastTerm;
    List<String>? lastRecent;
    late Widget results;
    Widget showResults(String term) {
      if (term == lastTerm &&
          (term.isNotEmpty || identical(lastRecent, recent))) {
        return results;
      }
      final found = _matches(term);
      final wasRecent = lastTerm?.isEmpty;
      lastTerm = term;
      lastRecent = recent;
      if (wasRecent != term.isEmpty || !listEquals(previous, found)) {
        previous = found;
        results = _searchResults(found, showRecent: term.isEmpty);
      }
      return results;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelListenableBuilder(
          listenable: fromIndex,
          builder: (_, _) => cap('B', index: fromIndex.value),
        ),
        gap(45),
        title('Search', 48),
        gap(32),
        PanelListenableBuilder(
          listenable: searchTerm,
          builder: (_, _) => searchTerm.value.isEmpty ? empty : filled,
        ),
        gap(18),
        Expanded(
          child: PanelListenableBuilder(
            listenable: searchTerm,
            builder: (_, _) => showResults(searchTerm.value),
          ),
        ),
      ],
    );
  }

  Widget _searchResults(List<Entry> found, {required bool showRecent}) {
    final results = Column(
      children: [
        Expanded(
          child: ListView.builder(
            key: const ValueKey('folio-search-results'),
            controller: searchResults,
            padding: EdgeInsets.zero,
            itemCount: found.isEmpty ? 1 : found.length,
            itemBuilder: (_, i) => found.isEmpty
                ? txt('No matching apps.', 17, true)
                : _searchRow(found[i]),
          ),
        ),
        line(),
        action('All applications   ↗', () => go(PageId.drawer)),
      ],
    );
    final safeBottom = bottom.clamp(20.0, 38.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row([
          txt(showRecent ? 'Recent' : 'Matches', 16, true, rose),
          txt(found.length.toString().padLeft(2, '0'), 15, true, rose),
        ]),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ime = MediaQuery.viewInsetsOf(context).bottom * unit;
              // Leave room for the divider and action even with a very tall IME.
              final padding = ime.clamp(safeBottom, constraints.maxHeight - 43);
              return Padding(
                padding: EdgeInsets.only(bottom: padding),
                child: results,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CoverClip extends CustomClipper<Rect> {
  const _CoverClip(this.exposed);
  final Rect exposed;

  @override
  Rect getClip(Size size) => exposed;

  @override
  bool shouldReclip(_CoverClip old) => exposed != old.exposed;
}
