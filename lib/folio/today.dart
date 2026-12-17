part of 'home.dart';

extension Today on _HomeState {
  static const options = ['Weather', 'Calendar', 'Music', 'Battery', 'Health'];
  Future<void> add() async {
    final key = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(),
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final k in [
              ...options.where((k) => !sections.contains(k)),
              'System widget',
            ])
              ListTile(
                title: txt(lang.cardLabel(k), 20),
                trailing: txt(lang.menu.addWidget, 16, true, rose),
                onTap: () => Navigator.pop(c, k),
              ),
          ],
        ),
      ),
    );
    if (key == null || !mounted) return;
    if (key == 'System widget') {
      await sys.currentState?.choose();
      return;
    }
    change(() {
      if (!sections.contains(key)) {
        sections.add(key);
        sections.sort(
          (a, b) => cardOrder.indexOf(a).compareTo(cardOrder.indexOf(b)),
        );
      }
    });
    if (cards.hasClients) cards.jumpTo(0);
  }

  Widget today() {
    final expanded = m.position > 1.5;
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
        row([title('Today', 42), action('＋ Add widget', add)]),
        Row(
          children: [
            action('←  Home', home),
            Expanded(child: line()),
            action(expanded ? 'Collapse ↓' : 'Expand ↑', expand),
          ],
        ),
        Expanded(
          child: ListView(
            controller: cards,
            padding: EdgeInsets.zero,
            physics: expanded ? null : const NeverScrollableScrollPhysics(),
            children: [
              for (final (i, k) in sections.indexed)
                Column(
                  children: [
                    if (i > 0) line(),
                    row([
                      Expanded(
                        child: k == 'Calendar'
                            ? tap(
                                () {
                                  updateView(() => monthOpen = !monthOpen);
                                  if (monthOpen && !expanded) m.settle(2);
                                },
                                SizedBox(
                                  height: 42,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: txt(
                                      '0${i + 1}     Calendar   /   ${DateFormat('MMM', 'en').format(DateTime.now())}  ${monthOpen ? '−' : '＋'}',
                                      16,
                                      true,
                                      rose,
                                    ),
                                  ),
                                ),
                              )
                            : SizedBox(
                                height: 42,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: txt(
                                    '0${i + 1}     $k',
                                    16,
                                    true,
                                    rose,
                                  ),
                                ),
                              ),
                      ),
                    ]),
                    card(k),
                    gap(17),
                  ],
                ),
              if (LauncherHost.available)
                SystemWidgetSection(key: sys, visible: expanded && !m.running),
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
    'Health' => _HealthCard(active: m.visible && !m.running && m.position >= 1),
    _ => const SizedBox.shrink(),
  };
}
