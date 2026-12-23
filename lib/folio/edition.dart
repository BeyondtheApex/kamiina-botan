part of 'home.dart';

extension Edition on _HomeState {
  Future<void> chooseRefreshRate() async {
    if (changingRate) return;
    try {
      await display.query();
    } catch (error) {
      debugPrint('FOLIO display modes $error');
      if (mounted) message(lang.menu.rateUnavailable);
      return;
    }
    if (!mounted) return;
    final rates = [0, ...display.modes.keys]..sort();
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(),
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          children: [
            txt('Refresh rate', 26),
            gap(8),
            for (final rate in rates) ...[
              line(),
              tap(
                () => Navigator.pop(context, rate),
                SizedBox(
                  height: 52,
                  child: row([
                    txt(rate == 0 ? 'Auto' : '$rate Hz', 18),
                    if (display.hz == rate) Icon(Icons.check, color: rose),
                  ]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (mounted && picked != null) await selectRate(picked);
  }

  String _withValue(String? note, String value) =>
      note == null ? value : '$note · $value';

  Widget setting(String label, String? sub, Widget trailing) => Column(
    children: [
      line(),
      SizedBox(
        height: 58,
        child: row([
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                txt(label, 18),
                if (sub != null) txt(sub, 11, false, const Color(0xff697e81)),
              ],
            ),
          ),
          trailing,
        ]),
      ),
    ],
  );
  Widget check(bool value, ValueChanged<bool> fn) => Checkbox(
    value: value,
    onChanged: (v) => change(() => fn(v ?? false)),
    shape: const RoundedRectangleBorder(),
    side: BorderSide(width: 1, color: ink),
    activeColor: ink,
    checkColor: paper,
  );
  Widget paperChoice(PaperTexture texture, String label) {
    final selected = m.paperTexture == texture;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: tap(
        () => change(() => m.paperTexture = texture),
        Container(
          alignment: Alignment.center,
          width: 76,
          height: 44,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? rose : ink.withValues(alpha: .18),
                width: selected ? 2 : 1,
              ),
            ),
          ),
          child: ExcludeSemantics(
            child: txt(label, 14, false, selected ? rose : ink),
          ),
        ),
      ),
    );
  }

  Widget slider(double value, ValueChanged<double> fn) => SizedBox(
    width: 145,
    child: Slider(
      value: value,
      activeColor: ink,
      onChanged: (v) {
        updateView(() => fn(v));
        m.refresh();
      },
      onChangeEnd: (_) => save(),
    ),
  );
  Widget group(String title, String? sub, List<Widget> Function() items) {
    final open = expandedGroup == title;
    const duration = Duration(milliseconds: 220);
    return Column(
      children: [
        line(),
        Semantics(
          header: true,
          button: true,
          expanded: open,
          child: tap(
            () => updateView(() => expandedGroup = open ? null : title),
            AnimatedContainer(
              duration: duration,
              decoration: BoxDecoration(
                color: open ? const Color(0xffe9f0ed) : const Color(0xfff6f7f2),
                border: Border(
                  left: BorderSide(
                    color: open ? rose : const Color(0xffc9d2ce),
                    width: 2,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        txt(title, 22),
                        if (sub != null)
                          txt(sub, 12, false, const Color(0xff637a7a)),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: duration,
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: open ? rose : riverTeal,
                      size: 21,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 6),
                  child: Column(children: items()),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget widthSetting({required bool index}) {
    final frame = Framing(m);
    final percent = ((index ? frame.drawerWidth : frame.searchWidth) / 4)
        .round();
    final note = index
        ? lang.notes?.indexWidthHint
        : lang.notes?.searchWidthHint;
    return setting(
      index ? 'Index width' : 'Search width',
      _withValue(note, '$percent%'),
      SizedBox(
        width: 145,
        child: Slider(
          value: index ? m.indexSplit : m.searchSplit,
          min: -1,
          max: 1,
          divisions: 12,
          activeColor: ink,
          onChanged: (v) {
            updateView(() {
              if (index) {
                m.indexSplit = v;
              } else {
                m.searchSplit = v;
              }
            });
            m.refresh();
          },
          onChangeEnd: (_) => save(),
        ),
      ),
    );
  }

  Widget edition() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        gap(14),
        cap('D'),
        title('Edition', 43),
        gap(15),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('folio-edition-scroll'),
            controller: editionScroll,
            child: Column(
              children: [
                group(
                  'Cover',
                  lang.notes?.coverHint,
                  () => [
                    setting(
                      'Character',
                      m.botan ? lang.notes?.botanHint : lang.notes?.ibukiHint,
                      _choices(const {false: 'Ibuki', true: 'Botan'}, m.botan, (
                        v,
                      ) {
                        if (m.botan == v) return;
                        m.botan = v;
                        if (palette.sync) applyColors();
                      }),
                    ),
                    setting(
                      'Clock',
                      lang.notes?.timeFormatHint,
                      action(
                        h12 ? '12 hours  ⌄' : '24 hours  ⌄',
                        () => change(() => h12 = !h12),
                      ),
                    ),
                    setting(
                      'Shortcuts layout',
                      lang.notes?.shortcutLayoutHint,
                      action(
                        '${layout.label}  ⇄',
                        () => change(() => layout = layout.next),
                      ),
                    ),
                    setting(
                      'Credits',
                      lang.notes?.creditsHint,
                      check(showCredit, (v) => showCredit = v),
                    ),
                    setting(
                      'Cover text',
                      lang.notes?.coverTextHint,
                      action('Edit  ↗', editCopy),
                    ),
                    playerSetting(),
                    favorites(selected),
                  ],
                ),
                colorSettings(),
                languageSettings(),
                group(
                  'Directory',
                  lang.notes?.directoryHint,
                  () => [
                    setting(
                      'Index icons',
                      lang.notes?.iconsHint,
                      check(icons, (v) => icons = v),
                    ),
                    setting(
                      'Index sensitivity',
                      _withValue(
                        lang.notes?.sensitivityHint,
                        '${indexSensitivity.toStringAsFixed(2)}×',
                      ),
                      SizedBox(
                        width: 145,
                        child: Slider(
                          min: .5,
                          max: 2,
                          divisions: 6,
                          activeColor: ink,
                          value: indexSensitivity,
                          onChanged: (value) =>
                              updateView(() => indexSensitivity = value),
                          onChangeEnd: (_) => save(),
                        ),
                      ),
                    ),
                    setting(
                      'Edge width',
                      _withValue(lang.notes?.edgeWidthHint, '$edgeWidth px'),
                      SizedBox(
                        width: 145,
                        child: Slider(
                          value: edgeWidth.toDouble(),
                          max: maxEdge.toDouble(),
                          divisions: maxEdge,
                          activeColor: ink,
                          onChanged: (v) =>
                              updateView(() => edgePixels = v.round()),
                          onChangeEnd: (_) => save(),
                        ),
                      ),
                    ),
                    setting(
                      'Loop groups',
                      lang.notes?.loopHint,
                      check(loopGroups, (v) => loopGroups = v),
                    ),
                    widthSetting(index: true),
                    widthSetting(index: false),
                    setting(
                      'Folders',
                      lang.notes?.foldersSettingsHint,
                      action('Manage  ↗', manageLibrary),
                    ),
                  ],
                ),
                group(
                  'Motion',
                  lang.notes?.motionHint,
                  () => [
                    setting(
                      'Refresh rate',
                      lang.notes?.rateHint,
                      action(
                        display.hz == 0 ? 'Auto  ⌄' : '${display.hz} Hz  ⌄',
                        chooseRefreshRate,
                      ),
                    ),
                    setting(
                      'Navigation speed',
                      _withValue(
                        lang.notes?.navigationHint,
                        '${m.speed.toStringAsFixed(2)}×',
                      ),
                      SizedBox(
                        width: 145,
                        child: Slider(
                          min: .75,
                          max: 2,
                          divisions: 5,
                          value: m.speed,
                          activeColor: ink,
                          onChanged: (v) => updateView(() => m.speed = v),
                          onChangeEnd: (_) => save(),
                        ),
                      ),
                    ),
                    setting(
                      'Home gestures',
                      swapGestures
                          ? lang.notes?.indexUpHint
                          : lang.notes?.todayUpHint,
                      action(
                        'Swap  ⇄',
                        () => change(() => swapGestures = !swapGestures),
                      ),
                    ),
                    setting(
                      'Swipe left to switch',
                      lang.notes?.characterSwipeHint,
                      check(
                        m.swipeCharacter,
                        (value) => m.swipeCharacter = value,
                      ),
                    ),
                    setting(
                      'Direct switch',
                      lang.notes?.switchHint,
                      check(directSwitch, (v) => directSwitch = v),
                    ),
                  ],
                ),
                group(
                  'Wallpaper',
                  lang.notes?.wallpaperHint,
                  () => [
                    setting(
                      'Live wallpaper',
                      lang.notes?.liveWallpaperHint,
                      action(
                        'Preview  ↗',
                        () => systemAction(LauncherHost.openLiveWallpaper),
                      ),
                    ),
                    setting(
                      'Desktop paper',
                      lang.notes?.desktopPaperHint,
                      check(m.desktopPaper, (v) => m.desktopPaper = v),
                    ),
                    setting(
                      'Paper texture',
                      lang.notes?.paperTextureHint,
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          paperChoice(
                            PaperTexture.foil,
                            (lang.notes ?? lang.menu).paperFoil,
                          ),
                          paperChoice(
                            PaperTexture.cotton,
                            (lang.notes ?? lang.menu).paperCotton,
                          ),
                        ],
                      ),
                    ),
                    setting(
                      'Desktop bubbles',
                      lang.notes?.desktopBubblesHint,
                      check(m.desktopBubbles, (v) => m.desktopBubbles = v),
                    ),
                    setting(
                      'Parallax',
                      lang.notes?.parallaxHint,
                      slider(m.amount, (v) => m.amount = v),
                    ),
                    setting(
                      'Sensor rate  /  Hz',
                      lang.notes?.samplingHint,
                      SizedBox(
                        width: 181,
                        child: row([
                          for (final hz in Motion.rates)
                            Semantics(
                              label: '$hz Hz',
                              selected: m.sensorHz == hz,
                              button: true,
                              child: tap(
                                () => change(() => m.sensorHz = hz),
                                SizedBox(
                                  width: 35,
                                  height: 46,
                                  child: Center(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: m.sensorHz == hz
                                                ? rose
                                                : Colors.transparent,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      child: txt(
                                        '$hz',
                                        16,
                                        false,
                                        m.sensorHz == hz ? rose : ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    ),
                    if (!m.botan) ...[
                      setting(
                        'Canopy density',
                        _withValue(
                          lang.notes?.canopyHint,
                          '${(m.canopy * 100).round()}%',
                        ),
                        slider(m.canopy, (v) => m.canopy = v),
                      ),
                      setting(
                        'Sunlight',
                        lang.notes?.sunHint,
                        slider((m.sun + 1) / 2, (v) => m.sun = v * 2 - 1),
                      ),
                      setting(
                        'Cast shadows',
                        lang.notes?.shadowsHint,
                        check(m.shadows, (v) => m.shadows = v),
                      ),
                    ],
                    setting(
                      m.botan ? 'Focus on Botan' : 'Focus on blossoms',
                      m.botan
                          ? lang.notes?.botanFocusHint
                          : lang.notes?.focusHint,
                      check(m.near, (v) => m.near = v),
                    ),
                    setting(
                      'Tap to toggle focus',
                      lang.notes?.tapFocusHint,
                      check(tapToFocus, (v) => tapToFocus = v),
                    ),
                  ],
                ),
                group(
                  'Today',
                  lang.notes?.todayHint,
                  () => [
                    setting(
                      CanvasStrings.of(context).manage,
                      lang.notes?.widgetOrderHint,
                      action('Manage  ↗', () {
                        openWidgetManager = true;
                        go(PageId.today);
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        line(),
        row([
          Flexible(
            flex: 16,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: action(
                'Restore defaults',
                () => change(() {
                  lang.restore(const {});
                  copy = _defaultCopy;
                  layout = _ShortcutLayout.columns;
                  showCredit = true;
                  h12 = false;
                  icons = false;
                  m.near = false;
                  tapToFocus = true;
                  m.sun = .22;
                  m.restoreArtwork(const {});
                  palette.restore(const {});
                  applyColors();
                  m.shadows = true;
                  m.amount = .82;
                  m.sensorHz = Motion.defaultHz;
                  indexSensitivity = 1;
                  m.indexSplit = m.searchSplit = 0;
                  edgePixels = null;
                  loopGroups = false;
                  m.speed = 1.25;
                  if (display.hz != 0) unawaited(selectRate(0));
                  m.desktopPaper = true;
                  m.desktopBubbles = false;
                  directSwitch = true;
                  swapGestures = false;
                  if (LauncherHost.available) {
                    unawaited(
                      SystemWidgetCanvas.resetWidgets()
                          .then((_) async {
                            if (mounted) await sys.currentState?.refresh();
                          })
                          .catchError((Object error) {
                            if (mounted) message(error.toString());
                          }),
                    );
                  }
                  cardOrder = [...Today.options];
                  sections = Today.options.where((k) => k != 'Health').toList();
                }),
              ),
            ),
          ),
          Flexible(
            flex: 8,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: action('Manager', () => LauncherHost.openManager()),
            ),
          ),
          Flexible(
            flex: 7,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: action('Done ✓', home),
            ),
          ),
        ]),
      ],
    );
  }
}
