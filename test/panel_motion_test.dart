import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:launcher_sdk/launcher_sdk.dart' show ScreenAction, ScreenEvent;
import 'package:launcher_widget_canvas/launcher_widget_canvas.dart';
import 'package:material_ui/material_ui.dart' show IconButton, TextField;
import 'package:search_home/app_directory.dart';
import 'package:search_home/catalog.dart';
import 'package:search_home/folio/home.dart';
import 'package:search_home/folio/motion.dart';
import 'package:search_home/folio/paper_effects.dart';
import 'package:search_home/folio/river.dart';
import 'package:search_home/folio/today_widget_deck.dart';
import 'package:search_home/folio/weather.dart';

// Run with flutter_tester and the bundled desktop assets.
Future<void> main() async {
  try {
    await verify().timeout(const Duration(seconds: 20));
    print('Folio panel motion checks passed');
    exit(0);
  } catch (error, stack) {
    print('$error\n$stack');
    exit(1);
  }
}

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void checkWeatherTimers() {
  final timers = <Timer>[];
  final weather = WeatherService();
  // No wall-clock waits or network calls. All timers are cancelled before
  // the event loop runs.
  runZoned(
    () {
      weather.setVisible('a', true);
      weather.setVisible('a', true);
      weather.setVisible('b', true);
      check(timers.length == 1, 'Weather copies scheduled multiple timers');
      weather.setVisible('a', false);
      check(timers.single.isActive, 'Visible weather lost refresh');
      weather.setVisible('b', false);
      check(!timers.single.isActive, 'Hidden weather timer still active');
      weather.setVisible('a', true);
      check(
        timers.length == 2 && timers.last.isActive,
        'Weather failed to resume',
      );
      weather.dispose();
      check(!timers.last.isActive, 'Disposed weather timer still active');
    },
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, delay, fn) {
        final timer = parent.createTimer(zone, delay, fn);
        timers.add(timer);
        return timer;
      },
    ),
  );
}

Future<void> verify() async {
  checkWeatherTimers();
  final binding = WidgetsFlutterBinding.ensureInitialized();
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  FlutterError.onError = (details) {
    stderr.writeln(details);
    exit(1);
  };
  final directory = GlobalKey();
  final capture = GlobalKey();
  final keyboard = ValueNotifier(0.0);
  runApp(
    ValueListenableBuilder(
      valueListenable: keyboard,
      child: RepaintBoundary(
        key: capture,
        child: AppDirectory(key: directory, child: const FolioHome()),
      ),
      builder: (_, height, child) => MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 860),
          viewInsets: EdgeInsets.only(bottom: height),
        ),
        child: child!,
      ),
    ),
  );
  await binding.endOfFrame;
  late final dynamic home;
  void findHome(Element e) {
    if (e is StatefulElement &&
        e.state.runtimeType.toString() == '_HomeState') {
      home = e.state;
    } else {
      e.visitChildren(findHome);
    }
  }

  findHome(binding.rootElement!);
  final dynamic playback = home.playback;
  playback.updateTrack({
    'active': true,
    'access': true,
    'playing': true,
    'position': 500,
  });
  check(playback.timer != null, 'Visible player needs a progress clock');
  check(!playback.battery.needed, 'Hidden battery card subscribed');
  home.setForeground(false);
  check(
    home.clock == null && playback.timer == null,
    'Background clock running',
  );
  home.setForeground(true);
  check(
    home.clock != null && playback.timer != null,
    'Foreground clocks not restored',
  );
  home.clock.cancel(); // Advance the minute explicitly below.
  final Motion motion = home.m;
  check(
    motion.effects.value.paper && !motion.effects.value.bubbles,
    'Missing preferences should use the desktop defaults',
  );
  for (final paper in [true, false]) {
    for (final bubbles in [true, false]) {
      motion.restoreArtwork({'desktopPaper': paper, 'desktopBubbles': bubbles});
      motion.syncPaper();
      final state = motion.effects.value;
      check(
        state.paper == paper && state.bubbles == bubbles,
        'Restored desktop settings were coupled',
      );
    }
  }
  motion.restoreArtwork({'paperTexture': 'cotton', 'desktopPaper': false});
  motion.syncPaper();
  check(
    motion.effects.value.texture == PaperTexture.cotton &&
        !motion.effects.value.paper,
    'Cotton must remain selected even with desktop paper off',
  );
  motion.restoreArtwork({});
  motion.syncPaper();
  check(
    motion.effects.value.texture == PaperTexture.foil,
    'Legacy profile texture',
  );
  final GlobalKey index = home.directory, canvas = home.sys;
  Future<void> frame(PageId page, double position) async {
    motion.jump(page, position);
    await binding.endOfFrame;
  }

  Future<void> publish(int count) async {
    final dynamic source = directory.currentState;
    source.setState(() {
      source.apps = List<Entry>.generate(
        count,
        (i) => Entry.fromAndroid({
          'label': 'App $i',
          'component': 'sample$i',
          'profile': 0,
          'group': String.fromCharCode(65 + i % 26),
        }),
      );
    });
    await binding.endOfFrame;
  }

  await publish(260);
  await frame(PageId.search, 1);
  home.input.text = 'sample';
  for (final action in [
    ScreenAction.desktopBlur,
    ScreenAction.desktopPause,
    ScreenAction.desktopResume,
    ScreenAction.desktopFocus,
  ]) {
    home.onScreenEvent(ScreenEvent(action, 0, false));
  }
  check(
    motion.page == PageId.search && home.input.text == 'sample',
    'Recents and focus changes must keep the open panel',
  );
  home.onScreenEvent(const ScreenEvent(ScreenAction.screenOff, 1, false));
  await binding.endOfFrame;
  check(
    motion.page == PageId.home &&
        motion.position == 0 &&
        home.input.text == '' &&
        home.searchTerm.value == '',
    'Unlock reset must close search and clear the query',
  );
  await frame(PageId.drawer, 1);
  home.onScreenEvent(const ScreenEvent(ScreenAction.userPresent, 2, false));
  await binding.endOfFrame;
  check(motion.page == PageId.home, 'USER_PRESENT must also reset the cover');
  final positions = [
    for (var i = 1; i <= 24; i++) i / 24,
    for (var i = 23; i >= 1; i--) i / 24,
  ];
  await frame(PageId.drawer, positions.first);
  final initial = index.currentWidget;
  check(initial != null, 'Index missing');
  for (final p in positions.skip(1)) {
    await frame(PageId.drawer, p);
    check(identical(index.currentWidget, initial), 'Index rebuilt at $p');
  }
  await frame(PageId.drawer, 1);
  check(playback.timer == null, 'Covered player kept its progress clock');
  final ValueNotifier<DateTime> minute = home.minute;
  minute.value = minute.value.add(const Duration(minutes: 1));
  await binding.endOfFrame;
  check(identical(index.currentWidget, initial), 'Clock rebuilt Index');
  await publish(13);
  check((index.currentWidget as dynamic).apps.length == 13, 'Stale apps');
  home.updateLibrary(() => home.library.outsideIndex.add(home.apps.first.id));
  await binding.endOfFrame;
  check((index.currentWidget as dynamic).apps.length == 12, 'Stale filter');
  await frame(PageId.home, 0);
  check(playback.timer != null, 'Revealed player clock not restored');
  playback.updateTrack({'playing': false, 'position': 500});
  check(playback.timer == null, 'Paused media kept its progress clock');
  playback.updateTrack({});
  final directoryState = index.currentState;
  check(directoryState != null, 'Index lost its prepared state');
  await frame(PageId.drawer, .5);
  check(identical(index.currentState, directoryState), 'Index remounted');
  await frame(PageId.home, 0);

  Iterable<T> widgets<T extends Widget>(Element root) sync* {
    if (root.widget case final T widget) yield widget;
    final children = <Element>[];
    root.visitChildren(children.add);
    for (final child in children) {
      yield* widgets<T>(child);
    }
  }

  Element panel(PageId id) {
    Element? result;
    void locate(Element e) {
      if (e.widget.key == ValueKey(id)) {
        result = e;
      } else {
        e.visitChildren(locate);
      }
    }

    locate(binding.rootElement!);
    return result!;
  }

  LauncherPanelHost host(PageId page) =>
      widgets<LauncherPanelHost>(panel(page)).single;
  FittedBox paperLayout() =>
      widgets<FittedBox>(binding.rootElement!)
          .singleWhere((w) => w.key == const ValueKey('folio-paper'));
  bool hasLocalRiver() =>
      widgets<River>(binding.rootElement!).any((w) => !w.detail);
  motion.swipeCharacter = true;
  await frame(PageId.character, .1);
  final sliding = paperLayout();
  var changes = 0;
  void changed() => changes++;
  motion.addListener(changed);
  for (final position in [.3, .8, .45]) {
    changes = 0;
    motion.dragTo(PageId.character, position / 2);
    motion.dragTo(PageId.character, position);
    check(motion.position == position && changes == 0, 'Premature drag paint');
    await binding.endOfFrame;
    check(changes == 1, 'Expected one drag update per frame');
    check(identical(sliding, paperLayout()), 'Drag rebuilt the outer layout');
    check(
      widgets<FractionalTranslation>(binding.rootElement!)
          .any((w) => w.translation.dx == -position),
      'Artwork stopped tracking the drag',
    );
  }
  motion.dragTo(PageId.character, .62);
  motion.settle(1);
  check(motion.start == .62 && motion.running, 'Lost last move before UP');
  motion.jump(PageId.character, .45);
  changes = 0;
  await binding.endOfFrame;
  check(changes == 0, 'Stale drag callback after takeover');
  motion.removeListener(changed);
  check(hasLocalRiver(), 'Missing fallback before pairing');
  motion.paired = true;
  await frame(PageId.character, .75);
  check(!hasLocalRiver(), 'Drag blocked wallpaper handoff');
  motion.paired = false;
  motion.swipeCharacter = false;
  await frame(PageId.home, 0);
  check(hasLocalRiver() && !identical(sliding, paperLayout()), 'Stale layout');
  T one<T extends Widget>() => widgets<T>(panel(PageId.search)).single;
  bool hasText(String label) =>
      widgets<Text>(panel(PageId.search))
          .any((w) => (w.data ?? w.textSpan?.toPlainText()) == label);
  check(!host(PageId.drawer).visible, 'Index not paused');
  final preparedField = one<TextField>();
  final editionView = widgets<SingleChildScrollView>(panel(PageId.edition))
      .first;
  double detailOpacity() {
    final detail = widgets<Positioned>(binding.rootElement!)
        .singleWhere((w) => w.key == const ValueKey('folio-detail'));
    return ((detail.child as IgnorePointer).child as Opacity).opacity;
  }

  await frame(PageId.edition, .15);
  check(detailOpacity() > 0, 'Detail vanished before the sheet reached it');
  await frame(PageId.edition, .2);
  check(detailOpacity() == 0, 'Edition still paints the covered detail');
  await frame(PageId.edition, .1);
  check(detailOpacity() == .8, 'Reverse drag did not restore detail');
  await frame(PageId.drawer, .2);
  check(detailOpacity() == .6, 'Index should still reveal detail');
  await frame(PageId.edition, 1);
  check(host(PageId.edition).visible, 'Edition hidden');
  await frame(PageId.home, 0);
  check(!host(PageId.edition).visible, 'Edition active on Home');
  check(
    identical(
      editionView,
      widgets<SingleChildScrollView>(panel(PageId.edition)).first,
    ),
    'Edition rebuilt on close',
  );
  check(identical(preparedField, one<TextField>()), 'Search shell rebuilt');

  await publish(260);
  await frame(PageId.search, positions.first);
  final field = one<TextField>(), list = one<ListView>();
  for (final p in positions.skip(1)) {
    await frame(PageId.search, p);
    check(identical(one<TextField>(), field), 'Search field rebuilt at $p');
    check(identical(one<ListView>(), list), 'Search list rebuilt at $p');
  }
  await frame(PageId.search, 1);
  final input = field.controller!;
  input.text = 'App';
  await binding.endOfFrame;
  final all = one<ListView>();
  check(
    hasText('260') && all.childrenDelegate is SliverChildBuilderDelegate,
    'Expected lazy app results',
  );
  input.text = 'app ';
  await binding.endOfFrame;
  check(identical(all, one<ListView>()), 'Identical matches rebuilt');
  input.text = 'App 1';
  await binding.endOfFrame;
  check(hasText('111'), 'Wrong prefix matches');
  final matches = one<ListView>();
  input.selection = const TextSelection.collapsed(offset: 2);
  for (final height in [100.0, 330.0, 0.0]) {
    keyboard.value = height;
    await binding.endOfFrame;
    check(identical(matches, one<ListView>()), 'IME or cursor rebuilt results');
  }
  for (final p in [.65, .3, .8, 1.0]) {
    await frame(PageId.search, p);
    check(identical(matches, one<ListView>()), 'Search reversal lost results');
  }
  await publish(13);
  check(hasText('04'), 'Search ignored directory change');
  home.updateLibrary(
    () => home.library.restore({
      'folders': [
        {
          'id': 'tools',
          'name': 'Tools',
          'group': 'T',
          // Keep the member outside the cover's first four shortcuts.
          'members': ['0:sample9'],
        },
      ],
    }),
  );
  input.text = 'missing';
  await binding.endOfFrame;
  check(hasText('No matching apps.'), 'No empty state');
  input.text = 'Tools';
  one<TextField>().onSubmitted!('Tools');
  await binding.endOfFrame;
  check(hasText('App 9'), 'Final edit did not open matching folder');
  one<TextField>().onSubmitted!('Tools');
  await binding.endOfFrame;
  check(!hasText('App 9'), 'Folder did not close');
  (one<TextField>().decoration!.suffixIcon! as IconButton).onPressed!();
  await binding.endOfFrame;
  check(input.text.isEmpty && hasText('Recent'), 'Clear lost recent apps');
  await frame(PageId.drawer, 1);
  home.fromIndex.value = true;
  home.go(PageId.search);
  await frame(PageId.switching, .65);
  final switching = one<TextField>();
  check(!switching.focusNode!.hasFocus, 'Early keyboard request');
  await frame(PageId.search, 1);
  await binding.endOfFrame;
  check(
    identical(switching, one<TextField>()) &&
        switching.focusNode!.hasFocus &&
        hasText('←  Index'),
    'Search landing',
  );
  home.back();
  check(motion.page == PageId.switching && motion.target == 0, 'Back to Index');
  await frame(PageId.drawer, 1);
  check(!switching.focusNode!.hasFocus, 'Keyboard stayed on Index');
  check(identical(switching, one<TextField>()), 'Search discarded on Index');
  home.recent = <String>['0:sample9'];
  await frame(PageId.search, 1);
  check(hasText('App 9') && hasText('01'), 'Stale recent apps on resume');
  await frame(PageId.home, 0);
  check(
    !host(PageId.search).visible && identical(switching, one<TextField>()),
    'Search shell not retained',
  );
  await frame(PageId.home, 0);

  SystemWidgetCanvas today() => canvas.currentWidget! as SystemWidgetCanvas;
  final prepared = canvas.currentState;
  check(
    prepared != null && !host(PageId.today).visible,
    'Today did not prepare while hidden',
  );
  await frame(PageId.today, positions.first);
  final compact = today(), state = canvas.currentState;
  check(identical(prepared, state), 'First open lost the prepared canvas');
  for (final p in [...positions.skip(1), 1.2, 1.5]) {
    await frame(PageId.today, p);
    check(identical(today(), compact), 'Today rebuilt at $p');
  }
  await frame(PageId.today, 2);
  check(today().allowPageSwipe, 'Expanded page swipe disabled');
  await frame(PageId.today, 1);
  check(!today().allowPageSwipe, 'Compact page swipe enabled');
  await frame(PageId.today, 0);
  check(!host(PageId.today).visible, 'Hidden canvas still visible');
  await frame(PageId.today, .25);
  check(
    host(PageId.today).visible && identical(state, canvas.currentState),
    'Reversal lost the live canvas',
  );
  await frame(PageId.home, 0);
  check(
    !host(PageId.today).visible && identical(state, canvas.currentState),
    'Closing Today disposed the canvas',
  );
  await frame(PageId.today, .5);
  check(
    host(PageId.today).visible && identical(state, canvas.currentState),
    'Reopened Today lost its canvas',
  );
  final board = canvas.currentState! as SystemWidgetCanvasState;
  home.updateView(
    () => board.populate(const [], {
      '_mixed': true,
      '_manualPages': true,
      'local:Weather': {
        'page': 0,
        'rect': [0, 0, 1, .42],
      },
      'local:Battery': {
        'page': 1,
        'rect': [0, .5, 1, .35],
      },
      'local:Calendar': {
        'page': 1,
        'rect': [0, 0, 1, .34],
      },
    }),
  );
  await frame(PageId.today, 1);
  bool mountedCard(String id) =>
      widgets<Positioned>(canvas.currentContext! as Element)
          .any((w) => w.key == ValueKey('local:$id'));
  check(
    widgets<TodayWidgetDeck>(panel(PageId.today)).single.pages.count == 2 &&
        mountedCard('Weather') &&
        mountedCard('Calendar'),
    'Compact shelf did not prepare both pages',
  );
  await frame(PageId.today, 2);
  check(
    mountedCard('Weather') && mountedCard('Calendar'),
    'Expanded shelf lost its swipe target',
  );
  check(!playback.battery.needed, 'Off-page battery subscription');
  widgets<TodayWidgetDeck>(panel(PageId.today)).single.pages.select(1);
  await frame(PageId.today, 1);
  check(playback.battery.needed, 'Visible battery card not subscribed');
  var batteryUpdates = 0;
  void batteryChanged() => batteryUpdates++;
  playback.battery.addListener(batteryChanged);
  playback.updateTrack({'playing': true, 'position': 90});
  check(batteryUpdates == 0, 'Media change notified battery card');
  check(playback.timer == null, 'Hidden music player ticking');
  playback.battery.removeListener(batteryChanged);
  playback.updateTrack({});
  check(
    mountedCard('Weather') &&
        mountedCard('Calendar') &&
        widgets<TodayWidgetDeck>(panel(PageId.today)).single.pages.index == 1,
    'Collapse lost the selected page',
  );
  await frame(PageId.home, 0);
  check(!playback.battery.needed, 'Hidden Today kept battery subscription');
  await frame(PageId.today, 1);
  check(
    widgets<TodayWidgetDeck>(panel(PageId.today)).single.pages.index == 1,
    'Reopening reset the page',
  );
  await frame(PageId.home, 0);
  await Future<void>.delayed(const Duration(seconds: 1));
  await frame(PageId.today, 1);
  check(
    widgets<TodayWidgetDeck>(panel(PageId.today)).single.pages.index == 1,
    'Reopening during the grace period reset the page',
  );
  await frame(PageId.home, 0);
  await Future<void>.delayed(const Duration(milliseconds: 3100));
  await binding.endOfFrame;
  check(
    widgets<TodayWidgetDeck>(panel(PageId.today)).single.pages.index == 0,
    'Today did not return to its initial page after the grace period',
  );
  binding.handleMemoryPressure();
  await binding.endOfFrame;
  check(canvas.currentState == null, 'Hidden canvas ignored memory pressure');
  check(index.currentState == null, 'Hidden Index ignored memory pressure');
  check(
    widgets<TextField>(panel(PageId.search)).isEmpty,
    'Search ignored memory pressure',
  );
  await frame(PageId.today, 1);
  check(
    canvas.currentState != null && !identical(state, canvas.currentState),
    'Canvas did not recover after memory pressure',
  );

  // Without a local River the panel margins must be transparent to Android.
  // Sample the moving edge too, where the old cover and detail used to bleed.
  motion.paired = true;
  for (final page in [
    PageId.drawer,
    PageId.search,
    PageId.edition,
    PageId.today,
    PageId.switching,
  ]) {
    for (final p in [.15, .35, 1.0]) {
      await frame(page, p);
      final f = Framing(motion);
      final boundary =
          capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: .5);
      try {
        final pixels = (await image.toByteData())!;
        final side = f.exposed.left > 0;
        final x = ((side ? f.exposed.left - 5 : 5) * image.width / 400).floor();
        final top = side
            ? 0
            : (f.exposed.bottom * image.height / pageHeight).ceil();
        var clear = 0;
        for (int y = top; y < image.height; y++) {
          if (pixels.getUint8((y * image.width + x) * 4 + 3) == 0) clear++;
        }
        check(
          clear >= (image.height - top) * .98,
          '$page at $p covered the wallpaper ($clear / ${image.height - top} clear)',
        );
      } finally {
        image.dispose();
      }
    }
  }
}
