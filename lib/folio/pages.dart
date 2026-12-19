part of 'home.dart';

extension Pages on _HomeState {
  Widget cover() {
    final now = DateTime.now();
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
                      const TextSpan(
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
                      style: const TextStyle(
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
            const Icon(Icons.north_east, size: 17, color: rose),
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
  Widget overlay(Framing f, Widget editionPanel) {
    final page = f.switching
        ? (f.mix < .5 ? PageId.drawer : PageId.search)
        : m.page;
    final rect = f.switching
        ? f.sharedPanel
        : switch (page) {
            PageId.drawer => f.drawerPanel,
            PageId.search => f.searchPanel,
            PageId.today => Rect.fromLTWH(
              0,
              f.shelf,
              400,
              pageHeight - f.shelf,
            ),
            _ => Rect.fromLTWH(0, f.edition, 400, pageHeight - 186.4),
          };
    final top = (inset + 2).clamp(32.0, 64.0);
    return Positioned.fromRect(
      rect: rect,
      child: ColoredBox(
        color: paper,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: page == PageId.today ? 455.667 : rect.height,
            maxHeight: page == PageId.today
                ? rect.height.clamp(455.667, pageHeight)
                : rect.height,
            child: Opacity(
              opacity: f.switching
                  ? (2 * f.mix - 1).abs()
                  : ((p - .18) / .82).clamp(0, 1),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  25,
                  (page == PageId.drawer || page == PageId.search) ? top : 0,
                  page == PageId.drawer ? 12 : 25,
                  page == PageId.search ? 0 : bottom.clamp(20, 38),
                ),
                child: IgnorePointer(
                  ignoring: f.switching,
                  child: switch (page) {
                    PageId.drawer => indexPage(),
                    PageId.search => searchPage(),
                    PageId.today => today(),
                    _ => editionPanel,
                  },
                ),
              ),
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
            fromIndex = true;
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

  Widget searchPage() {
    final term = input.text.trim();
    final found = term.isEmpty
        ? recent
              .map((id) => apps.where((a) => a.id == id).firstOrNull)
              .whereType<Entry>()
              .toList()
        : lookup(apps, term);
    if (found.isEmpty && term.isEmpty) found.addAll(selected);
    if (term.isNotEmpty) found.addAll(lookup(library.folders, term));
    void toggleFolder(_Folder f) => updateView(
      () => openSearchFolder = openSearchFolder == f.id ? null : f.id,
    );
    final header = <Widget>[
      cap('B', index: fromIndex),
      gap(45),
      title('Search', 48),
      gap(32),
      TextField(
        controller: input,
        focusNode: focus,
        onChanged: (_) => updateView(() {}),
        onSubmitted: (_) {
          if (found.firstOrNull case final _Folder folder) {
            toggleFolder(folder);
          } else if (found.isNotEmpty) {
            launch(found.first);
          }
        },
        style: const TextStyle(fontSize: 21, color: ink, fontFamily: 'serif'),
        decoration: InputDecoration(
          hintText: lang.menu.findApp,
          prefixIcon: const Icon(Icons.search, size: 22),
          suffixIcon: term.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => updateView(input.clear),
                ),
        ),
      ),
      gap(18),
      row([
        txt(term.isEmpty ? 'Recent' : 'Matches', 16, true, rose),
        txt(found.length.toString().padLeft(2, '0'), 15, true, rose),
      ]),
    ];
    final results = Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              for (final e in found)
                if (e is _Folder) ...[
                  folderRow(e, openSearchFolder == e.id, () => toggleFolder(e)),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    alignment: Alignment.topCenter,
                    child: openSearchFolder == e.id
                        ? folderContents(e)
                        : const SizedBox.shrink(),
                  ),
                ] else
                  item(e, search: true),
              if (found.isEmpty) txt('No matching apps.', 17, true),
            ],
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
        ...header,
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
