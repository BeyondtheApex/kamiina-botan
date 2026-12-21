part of 'home.dart';

extension Today on _HomeState {
  static const options = ['Weather', 'Calendar', 'Music', 'Battery', 'Health'];
  Future<void> add() async => sys.currentState?.choose();

  List<CanvasWidget> todayWidgets(bool expanded) => [
    for (final k in {...sections, ...cardOrder})
      CanvasWidget(
        id: k,
        label: lang.cardLabel(k),
        initiallyVisible: sections.contains(k),
        size: Size(350, switch (k) {
          'Weather' => 145,
          'Calendar' => 118,
          'Music' => 108,
          'Battery' => 111,
          _ => 125,
        }),
        icon: switch (k) {
          'Weather' => Icons.cloud_outlined,
          'Calendar' => Icons.calendar_month_outlined,
          'Music' => Icons.music_note_outlined,
          'Battery' => Icons.battery_charging_full,
          _ => Icons.favorite_outline,
        },
        expandable: true,
        builder: (c, i, editing) {
          final number = (i + 1).toString().padLeft(2, '0');
          final label = lang.cardLabel(k);
          final text = k == 'Calendar'
              ? '$number     $label   /   ${DateFormat('MMM', lang.menu.localeName).format(DateTime.now())}  ${monthOpen ? '−' : '＋'}'
              : '$number     $label';
          final heading = SizedBox(
            height: 42,
            child: Align(
              alignment: Alignment.centerLeft,
              child: txt(text, 16, true, rose),
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i > 0) line() else gap(1),
              if (k == 'Calendar')
                tap(() {
                  updateView(() => monthOpen = !monthOpen);
                  if (monthOpen && !expanded) m.settle(2);
                }, heading)
              else
                heading,
              card(k),
              gap(17),
            ],
          );
        },
      ),
  ];

  // Give the compact page its final constraints even when it is below the
  // fold. The paper clips the moving shelf. Only expansion changes its height.
  Widget todayOverlay(Framing f, Widget panel, {required bool shown}) {
    return Positioned(
      key: const ValueKey(PageId.today),
      left: 0,
      top: f.shelf,
      width: 400,
      height: f.shelfHeight,
      child: LauncherPanelHost(
        visible: shown,
        child: ColoredBox(
          color: paper,
          child: Opacity(
            opacity: ((f.w - .18) / .82).clamp(0, 1),
            child: Padding(
              padding: EdgeInsets.fromLTRB(25, 0, 25, bottom.clamp(20, 38)),
              child: panel,
            ),
          ),
        ),
      ),
    );
  }

  Widget Function() todayBuilder() {
    Widget body(bool expanded) => Builder(
      builder: (_) => RepaintBoundary(child: today(expanded: expanded)),
    );
    final compact = body(false);
    final full = body(true);
    return () => m.page == PageId.today && m.position > 1.5 ? full : compact;
  }

  Widget today({required bool expanded}) {
    // The folio stretches 400 × pageHeight to fill the screen. Compensate
    // just this sliver so canvas units remain square even on tall phones.
    final screen = MediaQuery.sizeOf(context);
    final canvasScaleY = (screen.width / 400) / (screen.height / pageHeight);
    void expand() => m.settle(expanded ? 1 : 2);
    return Column(
      children: [
        tap(
          expand,
          SizedBox(
            height: 28,
            child: Center(child: SizedBox(width: 37, child: line())),
          ),
        ),
        row([
          title('Today', 42),
          action('＋ ${CanvasStrings.of(context).add}', add),
        ]),
        Row(
          children: [
            action('←  Home', home),
            Expanded(child: line()),
            action(expanded ? 'Collapse ↓' : 'Expand ↑', expand),
          ],
        ),
        Expanded(
          child: CustomScrollView(
            controller: cards,
            physics: expanded ? null : const NeverScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: canvasScaleY,
                  child: Transform.scale(
                    alignment: Alignment.topCenter,
                    scaleY: canvasScaleY,
                    child: SystemWidgetCanvas(
                      key: sys,
                      widgets: todayWidgets(expanded),
                      systemWidgets: LauncherHost.available,
                      displayWidth: screen.width * 350 / 400,
                      area: const Size(350, 350),
                      growVertically: true,
                      showEmpty: false,
                      allowPageSwipe: expanded,
                      pagerBuilder: (_, pages) =>
                          TodayWidgetDeck(pages: pages, paper: paper),
                      onEdit: () {
                        if (monthOpen) updateView(() => monthOpen = false);
                        if (m.position < 2) m.settle(2);
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget card(String k) => switch (k) {
    'Weather' => _WeatherCard(weather, lang),
    'Calendar' => calendarGrid(),
    'Music' => music(expanded: true),
    'Battery' => batteryCard(),
    'Health' => PanelListenableBuilder(
      listenable: m,
      builder: (context, _) =>
          TickerMode.valuesOf(context).enabled &&
              m.page == PageId.today &&
              m.visible &&
              !m.running &&
              m.position >= 1
          ? const _HealthCard(active: true)
          : const _HealthCard(active: false),
    ),
    _ => const SizedBox.shrink(),
  };
}
