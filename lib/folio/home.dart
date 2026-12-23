import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';
import 'package:launcher_sdk/launcher_sdk.dart';
import 'package:launcher_widget_canvas/launcher_widget_canvas.dart';
import 'package:launcher_runtime/launcher_runtime.dart';
import 'package:intl/intl.dart';

import '../app_directory.dart';
import '../catalog.dart';
import '../desktop_strings.dart';

import 'languages.dart';
import 'media_controls.dart';
import 'motion.dart';
import 'palette.dart';
import 'paper_effects.dart' show PaperTexture;
import 'river.dart';
import 'today_widget_deck.dart';
import 'weather.dart';

part 'components.dart';
part 'pages.dart';
part 'edition.dart';
part 'colors.dart';
part 'today.dart';
part 'language.dart';
part 'index.dart';
part 'agenda.dart';
part 'health.dart';
part 'library.dart';
part 'app_menu.dart';
part 'editors.dart';
part 'playback.dart';
part 'weather_card.dart';

class FolioHome extends StatefulWidget {
  const FolioHome({super.key});
  @override
  State<FolioHome> createState() => _FolioHomeState();
}

class _FolioHomeState extends State<FolioHome> {
  final languages = FolioLanguages();
  StreamSubscription<StorageSnapshot>? _themeEvents;
  String mode = 'system';
  int? seed;

  @override
  void initState() {
    super.initState();
    if (LauncherHost.available) {
      _themeEvents = BoundProfile.theme.watch().listen((snapshot) {
        if (!mounted) return;
        setState(() {
          mode = snapshot.values['mode'] as String? ?? 'system';
          seed = int.tryParse(
            snapshot.values['seed'] as String? ?? '',
            radix: 16,
          );
        });
      }, onError: (Object e) => debugPrint('Profile theme: $e'));
    }
  }

  @override
  void dispose() {
    _themeEvents?.cancel();
    languages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark =
        mode == 'dark' ||
        (mode == 'system' &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final scheme = ColorScheme.fromSeed(
      seedColor: Color(0xff000000 | (seed ?? 0x153c4c)),
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    paper = dark ? scheme.surface : const Color(0xfffffefa);
    ink = dark ? scheme.onSurface : const Color(0xff153c4c);
    rose = seed != null
        ? scheme.primary
        : dark
        ? const Color(0xffffb0bd)
        : const Color(0xffaa5565);
    riverBank = dark ? scheme.surfaceContainerHighest : const Color(0xffe8dfd2);
    return ListenableBuilder(
      listenable: languages,
      builder: (context, _) => MaterialApp(
        locale: languages.menuLocale,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: [
          DesktopStrings.delegate,
          CanvasStrings.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: DesktopStrings.supportedLocales,
        theme: ThemeData(
          fontFamily: 'serif',
          scaffoldBackgroundColor: Colors.transparent,
          colorScheme: scheme.copyWith(surface: paper),
        ),
        home: _Home(languages),
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home(this.languages);
  final FolioLanguages languages;
  @override
  State<_Home> createState() => _HomeState();
}

enum _ShortcutLayout {
  columns('Columns'),
  vertical('Vertical'),
  row('Single row');

  const _ShortcutLayout(this.label);
  final String label;
  _ShortcutLayout get next => values[(index + 1) % values.length];
}

class _HomeState extends State<_Home> with TickerProviderStateMixin {
  late final Motion m = Motion(
    false,
    this,
    onHome: home,
    onConfiguration: load,
  );
  final input = TextEditingController(), focus = FocusNode();
  final searchTerm = ValueNotifier('');
  final openSearchFolder = ValueNotifier<String?>(null);
  final fromIndex = ValueNotifier(false);
  final directory = GlobalKey<_IndexDirectoryState>();
  final cards = ScrollController();
  final searchResults = ScrollController(keepScrollOffset: false);
  final editionScroll = ScrollController(keepScrollOffset: false);
  Timer? _panelReset;
  bool _panelWasOpen = false;
  bool openWidgetManager = false;
  final sys = GlobalKey<SystemWidgetCanvasState>();
  final store = const LauncherStorage.profile();
  final shared = const LauncherStorage.library();
  Future<void> _savingLibrary = Future.value();
  int? _libraryRevision;
  int _generation = 0;
  Future<void> _loadLibrary() async {
    final generation = ++_generation;
    await _savingLibrary;
    final snapshot = await shared.read();
    if (!mounted || generation != _generation) return;
    final data = snapshot.values;
    setState(() {
      _libraryRevision = snapshot.revision;
      library.restore(data);
      customPins = data['dock'] is List;
      pins = (data['dock'] as List?)?.whereType<String>().toList() ?? [];
      _lastItems = null;
    });
  }

  void _saveLibrary(Map<String, Object?> data) {
    if (!LauncherHost.available || data.isEmpty) return;
    final generation = _generation;
    _savingLibrary = _savingLibrary.then((_) async {
      if (generation != _generation) return;
      try {
        if (_libraryRevision == null) throw StateError('Profile is loading');
        _libraryRevision = await shared.writeBatch(
          data,
          expectedRevision: _libraryRevision,
        );
      } catch (error) {
        debugPrint('FOLIO Profile: $error');
        if (mounted) {
          message(error.toString());
          unawaited(_loadLibrary());
        }
      }
    });
  }

  void changeDock(List<String> ids) {
    // Replace only the visible app slots. Keep folders, missing apps and overflow.
    final visible = selected.map((e) => e.id).toSet();
    final result = <String>[];
    var i = 0;
    for (final id in pins) {
      if (visible.contains(id)) {
        if (i < ids.length) result.add(ids[i++]);
      } else if (!ids.contains(id)) {
        result.add(id);
      }
    }
    result.addAll(ids.skip(i));
    setState(() {
      pins = result;
      customPins = true;
    });
    _saveLibrary({'dock': result});
  }

  final weather = WeatherService();
  Timer? clock;
  final minute = ValueNotifier(DateTime.now());
  late final AppLifecycleListener lifecycle;
  _ShortcutLayout layout = _ShortcutLayout.columns;
  bool showCredit = true,
      tapToFocus = true,
      icons = false,
      h12 = false,
      customPins = false;
  final playback = _Playback();
  final palette = FolioPalette();
  final display = DisplayPreferences(
    activeMode: LauncherDisplay.activeMode,
    supportedModes: LauncherDisplay.supportedModes,
    setPreferredMode: LauncherDisplay.setPreferredMode,
  );
  bool changingRate = false;

  Future<void> selectRate(int rate, {bool restoring = false}) async {
    if (changingRate || !LauncherHost.available) return;
    changingRate = true;
    try {
      await display.request(rate);
      if (!mounted) return;
      setState(() {});
      if (!restoring) await save();
    } catch (error) {
      debugPrint('FOLIO refresh rate $error');
      if (mounted && !restoring) message(lang.menu.rateUnavailable);
    } finally {
      changingRate = false;
    }
  }

  String? preferredPlayer;
  List<String> copy = _defaultCopy;
  List<String> pins = [],
      recent = [],
      sections = ['Weather', 'Calendar', 'Music', 'Battery'];
  List<String> cardOrder = [...Today.options];
  bool swapGestures = false;
  StreamSubscription<ScreenEvent>? _screen;

  void onScreenEvent(ScreenEvent event) {
    if (!mounted || !resetsCover(event)) return;
    next = null;
    dragging = null;
    requestKeyboard = false;
    openWidgetManager = false;
    fromIndex.value = false;
    m.jump(PageId.home, 0);
    _panelReset?.cancel();
    _resetPanelProgress();
  }

  List<Entry>? _lastItems;
  List<Entry> apps = [];
  List<Entry> allApps = [];
  final library = _Library();
  FolioLanguages get lang => widget.languages;
  void updateLibrary(VoidCallback action) {
    final before = library.encode();
    final oldDock = pins;
    _lastItems = null;
    setState(action);
    final changes = library.encode();
    changes.removeWhere(
      (key, value) => jsonEncode(before[key]) == jsonEncode(value),
    );
    if (!listEquals(oldDock, pins)) changes['dock'] = pins;
    _saveLibrary(changes);
    m.refresh();
  }

  String? expandedGroup;
  int? edgePixels;
  bool loopGroups = false;
  double get screenPixels => View.of(context).physicalSize.width;
  // Both edge strips stay within the Index margin at any display density.
  int get maxEdge => (screenPixels * 25 / 400).floor().clamp(1, 1000);
  int get edgeWidth =>
      (edgePixels ?? (screenPixels * .04).round()).clamp(0, maxEdge);
  double indexSensitivity = 1;
  double appDragDistance = 0;
  bool closingAppRow = false;
  bool _edgeDrag = false, _vertical = false, _searchList = false;
  PageId? next;
  double drag = 0, base = 0, unit = 1;
  PageId? dragging;
  bool reverse = false;
  double get p => m.changingCharacter
      ? 0
      : m.page == PageId.switching
      ? 1
      : m.position.clamp(0, 1);
  double get inset => MediaQuery.viewPaddingOf(context).top * unit;
  double get bottom => MediaQuery.viewPaddingOf(context).bottom * unit;
  @override
  void initState() {
    super.initState();
    m.onCharacterChanged = () {
      if (palette.sync) applyColors();
      unawaited(save());
    };
    m.addListener(land);
    // Ignore cursor and composing-range changes, but include programmatic clears.
    input.addListener(() => searchTerm.value = input.text.trim());
    if (LauncherHost.available) {
      _screen = LiveWallpaper.screenEvents.listen(onScreenEvent);
      load();
    }
    lifecycle = AppLifecycleListener(
      onShow: () => setForeground(true),
      onHide: () => setForeground(false),
    );
    final state = WidgetsBinding.instance.lifecycleState;
    setForeground(
      state != AppLifecycleState.hidden && state != AppLifecycleState.paused,
    );
  }

  void setForeground(bool visible) {
    playback.setForeground(visible);
    clock?.cancel();
    clock = null;
    if (visible) updateClock();
  }

  void updateClock() {
    final now = DateTime.now(), last = minute.value;
    // Re-align every time, including after sleep or a late callback.
    clock?.cancel();
    clock = Timer(
      Duration(
        microseconds:
            Duration.microsecondsPerMinute -
            now.microsecondsSinceEpoch % Duration.microsecondsPerMinute,
      ),
      updateClock,
    );
    final newDay = !DateUtils.isSameDay(now, last);
    if (newDay || now.hour != last.hour || now.minute != last.minute) {
      minute.value = now;
      if (newDay) setState(() {}); // Refresh Today's calendar, too.
    }
  }

  void land() {
    if (m.page != PageId.home || m.position != 0) {
      _panelWasOpen = true;
      _panelReset?.cancel();
      _panelReset = null;
    }
    if (m.running || dragging != null) return;
    final canvas = sys.currentState;
    if (m.page == PageId.home &&
        canvas != null &&
        canvas.editing &&
        !canvas.pending) {
      unawaited(canvas.cancel());
    }
    if (next != null && m.position == 0 && !m.changingCharacter) {
      final target = next!;
      next = null;
      go(target);
    }
    if (m.page == PageId.home &&
        m.position == 0 &&
        next == null &&
        _panelWasOpen) {
      _panelWasOpen = false;
      _panelReset ??= Timer(const Duration(seconds: 3), _resetPanelProgress);
    }
    if (m.page == PageId.today && m.position >= 1 && openWidgetManager) {
      openWidgetManager = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && m.page == PageId.today) sys.currentState?.manage();
      });
    }
    if (m.page == PageId.search && m.position == 1 && requestKeyboard) {
      requestKeyboard = false;
      focus.requestFocus();
    }
  }

  bool requestKeyboard = false, monthOpen = false, directSwitch = true;

  void _resetPanelProgress() {
    _panelReset = null;
    if (!mounted || m.page != PageId.home || m.running || dragging != null) {
      return;
    }
    directory.currentState?.resetProgress();
    if (searchResults.hasClients) searchResults.jumpTo(0);
    if (editionScroll.hasClients) editionScroll.jumpTo(0);
    if (input.text.isNotEmpty) input.clear();
    openSearchFolder.value = null;
    expandedGroup = null;
    requestKeyboard = false;
    openWidgetManager = false;
    focus.unfocus();
    monthOpen = false;
    if (m.position != 0) m.jump(PageId.home, 0);
    if (cards.hasClients) cards.jumpTo(0);
    final canvas = sys.currentState;
    canvas?.resetPageProgress();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _screen?.cancel();
    _panelReset?.cancel();
    clock?.cancel();
    lifecycle.dispose();
    minute.dispose();
    playback.dispose();
    weather.dispose();
    cards.dispose();
    searchResults.dispose();
    editionScroll.dispose();
    input.dispose();
    searchTerm.dispose();
    openSearchFolder.dispose();
    fromIndex.dispose();
    focus.dispose();
    m.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      await _loadLibrary();
      final raw = (await store.read(keys: ['folio.v1'])).values['folio.v1'];
      if (raw is! String || !mounted) return;
      final a = jsonDecode(raw) as Map;
      final requested = a['refreshHz'];
      final hz = requested is int && requested > 0 ? requested : 0;
      if (hz != display.hz) unawaited(selectRate(hz, restoring: true));
      setState(() {
        layout =
            _ShortcutLayout.values
                .where((v) => v.name == a['shortcutLayout'])
                .firstOrNull ??
            (a['twoColumns'] == false
                ? _ShortcutLayout.row
                : _ShortcutLayout.columns);
        preferredPlayer = a['preferredPlayer'] as String?;
        showCredit = a['showCredit'] as bool? ?? true;
        final labels = a['coverText'];
        copy =
            labels is List &&
                labels.length == _defaultCopy.length &&
                labels.every((v) => v is String)
            ? List<String>.from(labels)
            : _defaultCopy;
        icons = a['icons'];
        h12 = a['h12'];
        sections = List<String>.from(a['cards'])
            .where(Today.options.contains)
            .toSet()
            .toList();
        cardOrder = <String>{
          if (a['cardOrder'] is List)
            ...(a['cardOrder'] as List).whereType<String>().where(
              Today.options.contains,
            )
          else
            ...sections,
          ...Today.options,
        }.toList();
        swapGestures = a['swapGestures'] == true;
        directSwitch = a['directSwitch'] as bool? ?? true;
        m.speed = (a['speed'] as num?)?.toDouble().clamp(.75, 2) ?? 1.25;
        m.near = a['near'];
        tapToFocus = a['tapToFocus'] != false;
        m.shadows = a['shadow'];
        m.sun = a['sun'];
        m.amount = a['amount'];
        m.restoreRate(a['sensorHz']);
        m.restoreSplits(a);
        m.restoreArtwork(a);
        palette.restore(a);
        loopGroups = a['loopGroups'] == true;
        edgePixels = a['edgePixels'] is int ? a['edgePixels'] as int : null;
        lang.restore(a);
        _lastItems = null;
        indexSensitivity =
            (a['indexSensitivity'] as num?)?.toDouble().clamp(.5, 2) ?? 1;
      });
      m.refresh();
    } catch (e) {
      debugPrint('FOLIO config $e');
    }
  }

  Future<void> save() async {
    if (!LauncherHost.available) return;
    try {
      await store.writeBatch({
        'folio.v1': jsonEncode({
          'h12': h12,
          'shortcutLayout': layout.name,
          'showCredit': showCredit,
          'preferredPlayer': preferredPlayer,
          'coverText': copy,
          'icons': icons,
          'cards': sections,
          'cardOrder': cardOrder,
          'swapGestures': swapGestures,
          'directSwitch': directSwitch,
          'speed': m.speed,
          'refreshHz': display.hz,
          'near': m.near,
          'tapToFocus': tapToFocus,
          'shadow': m.shadows,
          'amount': m.amount,
          'sensorHz': m.sensorHz,
          'indexSplit': m.indexSplit,
          'searchSplit': m.searchSplit,
          'edgePixels': edgePixels,
          'loopGroups': loopGroups,
          ...lang.encode(),
          'indexSensitivity': indexSensitivity,
          'sun': m.sun,
          'desktopPaper': m.desktopPaper,
          'paperTexture': m.paperTexture.name,
          'desktopBubbles': m.desktopBubbles,
          'swipeCharacter': m.swipeCharacter,
          'character': m.botan ? 'botan' : 'ibuki',
          FolioPalette.key: palette.encode(),
          'canopy': m.canopy,
        }),
      });
    } catch (e) {
      debugPrint('FOLIO save $e');
    }
  }

  void updateView(VoidCallback fn) => setState(fn);
  void change(VoidCallback action) {
    setState(action);
    m.refresh();
    save();
  }

  void home() {
    if (m.page == PageId.home && !m.running && m.position == 0 && next == null)
      return;
    if (m.changingCharacter) {
      dragging = null;
      next = null;
      if (!m.running) m.settle(0);
      return;
    }
    _panelReset?.cancel();
    _panelReset = null;
    next = null;
    focus.unfocus();
    requestKeyboard = false;
    fromIndex.value = false;
    m.closePanel();
  }

  void go(PageId target) {
    if (m.changingCharacter) {
      next = target;
      dragging = null;
      m.settle(m.running ? m.target : m.position.roundToDouble());
      return;
    }
    _panelReset?.cancel();
    _panelReset = null;
    if (directSwitch &&
        m.position == 1 &&
        ((m.page == PageId.drawer && target == PageId.search) ||
            (m.page == PageId.search && target == PageId.drawer))) {
      next = null;
      focus.unfocus();
      requestKeyboard = target == PageId.search;
      if (requestKeyboard) {
        input.clear();
        openSearchFolder.value = null;
      } else {
        fromIndex.value = false;
      }
      m.switchPanel(target);
      return;
    }
    if (m.position > 0 && m.page != target) {
      final keepIndex = fromIndex.value && target == PageId.search;
      home();
      fromIndex.value = keepIndex;
      next = target;
      return;
    }
    if (target == PageId.search) {
      openSearchFolder.value = null;
      input.clear();
      requestKeyboard = true;
    }
    m.page = target;
    m.settle(1);
  }

  void back() {
    if (sys.currentState?.editing == true) {
      sys.currentState?.cancel();
      return;
    }
    if (m.page == PageId.today && m.position > 1.5) {
      m.settle(1);
    } else if (m.page == PageId.search && fromIndex.value) {
      fromIndex.value = false;
      go(PageId.drawer);
    } else {
      home();
    }
  }

  int? _heldPointer;
  double _resumeGoal = 0;
  void _holdCharacter(PointerDownEvent event) {
    if (!m.changingCharacter || !m.running || _heldPointer != null) return;
    _heldPointer = event.pointer;
    _resumeGoal = m.target;
    m.jump(PageId.character, m.position);
  }

  void _releaseCharacter(PointerEvent event) {
    if (_heldPointer != event.pointer) return;
    _heldPointer = null;
    if (m.changingCharacter && !m.running && dragging == null) {
      m.settle(_resumeGoal);
    }
  }

  void begin(DragStartDetails details, bool vertical) {
    if (m.page == PageId.switching || sys.currentState?.editing == true) return;
    final origin = details.localPosition;
    _vertical = vertical;
    _edgeDrag = false;
    _searchList = false;
    dragging = null;
    // Use screen coordinates before the paper transform. A vertical edge
    // scrub is orthogonal to Android's horizontal back gesture.
    final bounds = MediaQuery.systemGestureInsetsOf(context);
    final size = MediaQuery.sizeOf(context);
    final start = details.globalPosition;
    if (vertical
        ? start.dy < bounds.top || start.dy >= size.height - bounds.bottom
        : start.dx < bounds.left || start.dx >= size.width - bounds.right) {
      return;
    }
    if (m.changingCharacter && !vertical) {
      _heldPointer = null;
      next = null;
      dragging = PageId.character;
      base = m.position;
      reverse = false;
      drag = 0;
      m.jump(PageId.character, base);
      return;
    }
    final f = Framing(m);
    if (m.changingCharacter) {
      _heldPointer = null;
      dragging = PageId.character;
      drag = 0;
      return;
    }
    if (m.position > 0) {
      if (m.page == PageId.drawer && vertical) {
        final edge = edgeWidth * 400 / screenPixels;
        if (m.position == 1 &&
            edge > 0 &&
            (origin.dx < edge || origin.dx >= 400 - edge)) {
          _edgeDrag = true;
          directory.currentState?.beginScrub();
          return;
        }
        if (!f.aperture.contains(origin)) return;
      } else if (m.page == PageId.today && !vertical) {
        if (!f.detail.contains(origin)) return;
      } else if (m.page == PageId.search) {
        if (vertical && !f.strip.contains(origin)) return;
        _searchList = !vertical && f.searchPanel.contains(origin);
      } else if (vertical !=
          (m.page == PageId.today || m.page == PageId.edition)) {
        return;
      }
    }
    next = null;
    base = m.position;
    drag = 0;
    reverse = vertical && m.page == PageId.search;
    dragging = m.page;
    if (base == 0) {
      final y = details.localPosition.dy;
      if (!vertical) {
        if (Framing(m).main.contains(origin)) {
          dragging = PageId.home;
        } else if (y < 320) {
          dragging = m.swipeCharacter ? PageId.character : PageId.search;
        } else {
          dragging = null;
        }
      } else {
        dragging = PageId.home;
      }
    }
    if (m.running && dragging != null) m.jump(m.page, base);
  }

  double span(PageId a) => switch (a) {
    PageId.character => 400,
    PageId.drawer => Framing(m).drawerWidth,
    PageId.search => 165,
    PageId.today => 280,
    _ => 340,
  };
  double sign(PageId a) {
    if (base == 0 && (a == PageId.drawer || a == PageId.today))
      return _vertical ? -1 : 1;
    if (a == PageId.drawer || a == PageId.today) return _vertical ? -1 : 1;
    return reverse ? 1 : -1;
  }

  bool get _closeToday => dragging == PageId.today && !_vertical && base > 0;
  void move(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    if (_edgeDrag) {
      directory.currentState?.scrub(delta);
      return;
    }
    if (dragging == null || delta == 0) return;
    if (_searchList && drag == 0) reverse = delta < 0;
    drag += delta;
    if (dragging == PageId.home) {
      if (_vertical) {
        reverse = drag > 0;
        dragging = reverse
            ? PageId.search
            : swapGestures
            ? PageId.drawer
            : PageId.today;
      } else {
        dragging = drag < 0
            ? (m.swipeCharacter ? PageId.character : PageId.search)
            : swapGestures
            ? PageId.today
            : PageId.drawer;
      }
    }
    final a = dragging!;
    if (a == PageId.search && base == 0) {
      fromIndex.value = false;
      openSearchFolder.value = null;
      if (input.text.isNotEmpty) input.clear();
    }
    if (a == PageId.character) {
      if (_vertical) return;
      m.dragTo(a, (base - drag / span(a)).clamp(0.0, 1.0));
      return;
    }
    if (_closeToday) {
      m.dragTo(a, base * (1 + drag / span(a)).clamp(0.0, 1.0));
      return;
    }
    final max = a == PageId.today && base >= .99 ? 2.0 : 1.0;
    final min = base >= 1.99 ? 1.0 : 0.0;
    m.dragTo(a, (base + sign(a) * drag / span(a)).clamp(min, max));
  }

  void end(DragEndDetails? details) {
    if (_edgeDrag) {
      _edgeDrag = false;
      return;
    }
    final closeToday = _closeToday;
    final a = dragging;
    dragging = null;
    if (a == null) return;
    final speed = ((details?.primaryVelocity ?? 0) * sign(a) / span(a) * .13)
        .clamp(-.43, .43);
    if (a == PageId.character) {
      if (_vertical) {
        if (details != null &&
            (drag > 70 || (details.primaryVelocity ?? 0) > 680)) {
          next = PageId.search;
        }
        m.settle(_resumeGoal);
        return;
      }
      final fast = (details?.primaryVelocity ?? 0).abs() > 680;
      final goal = details == null
          ? 0.0
          : fast
          ? (speed > 0 ? 1.0 : 0.0)
          : (m.position + speed).roundToDouble().clamp(0.0, 1.0);
      m.settle(goal);
      return;
    }
    if (closeToday) {
      m.settle(
        details != null && m.position / base + speed < .5
            ? 0
            : base.roundToDouble().clamp(1, 2),
      );
      return;
    }
    final goal = details == null
        ? base.roundToDouble()
        : (m.position + speed).roundToDouble().clamp(
            base >= 1.99 ? 1.0 : 0.0,
            a == PageId.today && base >= .99 ? 2.0 : 1.0,
          );
    requestKeyboard = goal == 1 && a == PageId.search;
    if (!requestKeyboard) focus.unfocus();
    m.settle(goal);
  }

  void message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> launch(Entry entry) async {
    if (entry.component == null) {
      message(entry.name);
      return;
    }
    try {
      await LauncherHost.launch(entry.component!, entry.profile);
      if (!mounted) return;
      recent = [
        entry.id,
        ...recent.where((id) => id != entry.id),
      ].take(6).toList();
      home();
    } catch (e) {
      if (mounted) message(lang.menu.openFailed(entry.name));
    }
  }

  List<Entry> get _preferred => customPins
      ? pins
            .map((id) => apps.where((a) => a.id == id).firstOrNull)
            .whereType<Entry>()
            .take(4)
            .toList()
      : [
          for (final role in [
            ['电话', 'Phone', '拨号'],
            ['微信', 'WeChat'],
            ['相机', 'Camera'],
            ['相册', 'Photos', '图库', 'Gallery'],
          ])
            if (apps
                    .where(
                      (a) =>
                          role.contains(a.systemLabel ?? a.name) &&
                          a.profileKind == 'current',
                    )
                    .firstOrNull
                case final e?)
              e,
        ];
  List<Entry> get selected {
    final preferred = _preferred;
    if (customPins || preferred.isNotEmpty) return preferred;
    return apps.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = AppDirectory.of(context);
    if (!identical(items, _lastItems)) {
      _lastItems = items;
      allApps = items;
      apps = items.where((app) => !library.hidden.contains(app.id)).toList()
        ..sort((a, b) {
          final order = a.initial.compareTo(b.initial);
          return order != 0 ? order : a.name.compareTo(b.name);
        });
    }
    unit = pageHeight / MediaQuery.sizeOf(context).height;
    // Reuse the page bodies across motion ticks. A new directory snapshot,
    // settings change or other Home rebuild replaces these lazy builders.
    Widget sheet(Widget Function() build) =>
        Builder(builder: (_) => RepaintBoundary(child: build()));
    final indexPanel = sheet(indexPage);
    final searchPanel = sheet(searchPage);
    final editionPanel = sheet(edition);
    final todayPanel = todayBuilder();
    final panels = {
      PageId.drawer: indexPanel,
      PageId.search: searchPanel,
      PageId.edition: editionPanel,
    };
    final resting = Framing(m);
    final hiddenToday = todayOverlay(resting, todayPanel(), shown: false);
    final hidden = {
      for (final entry in panels.entries)
        entry.key: overlay(resting, entry.key, entry.value, shown: false),
    };
    // CharacterSlide listens to motion itself. Keep the outer layout fixed
    // for a drag, but let a wallpaper handoff replace the local scene.
    ({bool local, Widget layout})? slide;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: AnimatedBuilder(
        animation: m,
        child: RepaintBoundary(
          child: ValueListenableBuilder(
            valueListenable: minute,
            builder: (_, now, _) => cover(now),
          ),
        ),
        builder: (context, coverPage) {
          final current = slide;
          if (m.changingCharacter &&
              current != null &&
              current.local == m.localRiver) {
            return current.layout;
          }
          final f = Framing(m);
          final coverOpacity = (1 - 2.25 * p).clamp(0.0, 1.0);
          final foreground = f.switching
              ? (f.mix < .5 ? PageId.drawer : PageId.search)
              : m.page;
          final layout = PopScope(
            canPop: false,
            onPopInvokedWithResult: (pop, _) {
              if (!pop && m.page != PageId.home) back();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (m.samsungWake)
                  WakeBackdrop(m)
                else if (m.localRiver)
                  River(m),
                FittedBox(
                  key: const ValueKey('folio-paper'),
                  fit: BoxFit.fill,
                  child: SizedBox(
                    width: 400,
                    height: pageHeight,
                    child: MediaQuery.withNoTextScaling(
                      child: DefaultTextStyle(
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 16,
                          color: ink,
                        ),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          dragStartBehavior: DragStartBehavior.down,
                          onHorizontalDragStart: (d) => begin(d, false),
                          onHorizontalDragUpdate: move,
                          onHorizontalDragEnd: end,
                          onHorizontalDragCancel: () {
                            if (!_vertical) end(null);
                          },
                          onVerticalDragStart: (d) => begin(d, true),
                          onVerticalDragUpdate: move,
                          onVerticalDragEnd: end,
                          onVerticalDragCancel: () {
                            if (_vertical) end(null);
                          },
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned.fill(
                                child: ClipRect(
                                  clipper: _CoverClip(f.exposed),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          ignoring: p >= .45,
                                          child: Opacity(
                                            opacity: coverOpacity,
                                            child: TickerMode(
                                              enabled: coverOpacity > 0,
                                              child: coverPage!,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (f.switching || f.d + f.c + f.w < .5)
                                        Positioned.fromRect(
                                          key: const ValueKey('folio-strip'),
                                          rect: f.strip,
                                          child: Opacity(
                                            opacity: f.switching
                                                ? f.mix
                                                : (1 - (f.d + f.c + f.w) * 2)
                                                      .clamp(0, 1),
                                            child: tap(
                                              () {
                                                if (m.page == PageId.search) {
                                                  back();
                                                } else {
                                                  fromIndex.value = false;
                                                  go(PageId.search);
                                                }
                                              },
                                              CharacterSlide(
                                                m,
                                                (botan) => AnimatedBuilder(
                                                  animation: m.tilt,
                                                  builder: (context, child) =>
                                                      Transform.translate(
                                                        offset: Offset(
                                                          m.x * m.amount * 2,
                                                          m.y * m.amount * 12,
                                                        ),
                                                        child: child,
                                                      ),
                                                  child: Transform.scale(
                                                    scale: 1.14,
                                                    child: Image.asset(
                                                      botan
                                                          ? 'assets/folio/botan-leaf.jpg'
                                                          : 'assets/folio/leaf.jpg',
                                                      // Both strips have a single authored resolution.
                                                      scale: 1,
                                                      fit: BoxFit.cover,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      // Keep the decoded branch and water textures when the cover drops out.
                                      Positioned.fromRect(
                                        key: const ValueKey('folio-detail'),
                                        rect: f.detail,
                                        child: IgnorePointer(
                                          ignoring: f.d + f.s + f.c >= .5,
                                          child: Opacity(
                                            opacity:
                                                !f.exposed.overlaps(f.detail)
                                                ? 0
                                                : (1 - (f.d + f.s + f.c) * 2)
                                                      .clamp(0, 1),
                                            child: tap(() {
                                              if (m.page == PageId.today) {
                                                back();
                                              } else {
                                                go(PageId.today);
                                              }
                                            }, River(m, detail: true)),
                                          ),
                                        ),
                                      ),
                                      if (m.page == PageId.drawer ||
                                          (tapToFocus &&
                                              (m.page == PageId.home ||
                                                  m.page == PageId.edition)))
                                        Positioned.fromRect(
                                          rect: f.main,
                                          child: tap(() {
                                            if (m.page == PageId.drawer) {
                                              back();
                                            } else {
                                              change(() => m.near = !m.near);
                                            }
                                          }, const SizedBox.expand()),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              if (m.page == PageId.today && m.position > 0)
                                todayOverlay(f, todayPanel(), shown: true)
                              else
                                hiddenToday,
                              for (final entry in panels.entries)
                                if (entry.key == foreground)
                                  overlay(
                                    f,
                                    entry.key,
                                    entry.value,
                                    shown: true,
                                  )
                                else
                                  hidden[entry.key]!,
                              if (m.changingCharacter)
                                Positioned.fill(
                                  child: Listener(
                                    behavior: HitTestBehavior.opaque,
                                    onPointerDown: _holdCharacter,
                                    onPointerUp: _releaseCharacter,
                                    onPointerCancel: _releaseCharacter,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
          slide = m.changingCharacter
              ? (local: m.localRiver, layout: layout)
              : null;
          return layout;
        },
      ),
    );
  }
}
