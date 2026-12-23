import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:launcher_sdk/launcher_sdk.dart' show ScreenAction, ScreenEvent;
import 'package:search_home/folio/motion.dart';
import 'package:search_home/folio/river.dart';

// Run with flutter_tester and the Folio artwork in the asset bundle.
Future<void> main() async {
  try {
    await verify().timeout(const Duration(seconds: 25));
    await verifyLockScene().timeout(const Duration(seconds: 15));
    await verifyWake().timeout(const Duration(seconds: 12));
    print('River focus lifecycle checks passed');
    exit(0);
  } catch (error, stack) {
    print('$error\n$stack');
    exit(1);
  }
}

// Search covers the entire desktop artwork. Sleep must restore the same
// cover pixels as the launcher, without waiting for a fresh IPC packet.
Future<void> verifyLockScene() async {
  final binding = WidgetsBinding.instance;
  final owner = GlobalKey<_OwnerState>();
  final capture = GlobalKey();
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: capture,
        child: _Owner(key: owner),
      ),
    ),
  );
  await binding.endOfFrame;
  final m = owner.currentState!.m;
  m.near = false;
  m.jump(PageId.search, 1);
  Future<List<int>> capturePixels() async {
    await binding.endOfFrame;
    final boundary =
        capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: .2);
    try {
      final bytes = (await image.toByteData())!;
      return [
        for (var i = 0; i < bytes.lengthInBytes; i += 4) bytes.getUint32(i),
      ];
    } finally {
      image.dispose();
    }
  }

  if ((await capturePixels()).toSet().length > 32) {
    throw StateError('Search must obscure the desktop artwork');
  }
  m.resetWallpaperCover();
  var locked = <int>[];
  for (var i = 0; i < 100; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 40));
    locked = await capturePixels();
    if (locked.toSet().length > 32) break;
  }
  if (locked.toSet().length <= 32 || m.page != PageId.home) {
    throw StateError('Lock screen did not return to the cover');
  }
  m.jump(PageId.home, 0);
  if (!listEquals(locked, await capturePixels())) {
    throw StateError('Lock and home framing must match');
  }
  m.paired = false;
  m.syncPaper();
  if (!m.effects.value.paper || !m.effects.value.bubbles) {
    throw StateError('Standalone wallpaper lost its decorations');
  }
  runApp(const SizedBox.shrink());
  await binding.endOfFrame;
}

Future<void> verifyWake() async {
  final events = StreamController<ScreenEvent>.broadcast(sync: true);
  final binding = WidgetsBinding.instance;
  final owner = GlobalKey<_OwnerState>();
  final ready = Completer<ui.Image>();
  final width = binding.platformDispatcher.views.first.physicalSize.shortestSide
      .round()
      .clamp(1, 1440);
  final previous = ui.Image.onCreate;
  ui.Image.onCreate = (image) {
    previous?.call(image);
    if (image.width == width &&
        image.height == (354.4 * width / 400).round() &&
        !ready.isCompleted)
      ready.complete(image);
  };
  try {
    runApp(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _Owner(key: owner, events: events.stream),
      ),
    );
    final crop = await ready.future;
    final pixels = (await crop.toByteData())!;
    if ({
          for (var i = 0; i < pixels.lengthInBytes; i += 400)
            pixels.getUint32(i),
        }.length <
        64) {
      throw StateError('Wake cover did not capture the illustration');
    }
    await binding.endOfFrame;
    Future<void> expectCover(ScreenAction action, bool expected) async {
      events.add(ScreenEvent(action, 0, null));
      await binding.endOfFrame;
      final root = owner.currentContext! as Element;
      var found = false;
      void scan(Element child) {
        if (child.widget is RawImage) found = true;
        child.visitChildren(scan);
      }

      scan(root);
      if (found != expected)
        throw StateError(
          'Unexpected wake backdrop after $action, expected $expected',
        );
    }

    await expectCover(ScreenAction.desktopPause, false);
    await expectCover(ScreenAction.desktopResume, false);
    await expectCover(ScreenAction.desktopPause, false);
    final m = owner.currentState!.m;
    m.tilt.value = const Offset(.6, -.5);
    await expectCover(ScreenAction.screenOff, true);
    if (m.tilt.value != Offset.zero)
      throw StateError('Wake cover and wallpaper have different poses');
    await expectCover(ScreenAction.desktopResume, true);
    await expectCover(ScreenAction.screenOff, true);
    await expectCover(ScreenAction.screenOn, true);
    await expectCover(ScreenAction.userPresent, true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await expectCover(ScreenAction.desktopFocus, true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    await expectCover(ScreenAction.userPresent, false);
    await expectCover(ScreenAction.desktopPause, false);
    await expectCover(ScreenAction.screenOff, true);
    binding.handleMemoryPressure();
    await expectCover(ScreenAction.desktopResume, false);
    await expectCover(ScreenAction.screenOff, false);
    await expectCover(ScreenAction.desktopResume, false);
  } finally {
    ui.Image.onCreate = previous;
    runApp(const SizedBox.shrink());
    await binding.endOfFrame;
    await events.close();
  }
}

class _Owner extends StatefulWidget {
  const _Owner({super.key, this.events});
  final Stream<ScreenEvent>? events;
  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> with TickerProviderStateMixin {
  // Isolate the artwork pixels from the independently animated background.
  late final m = Motion(widget.events == null, this)
    ..near = true
    ..paired = true
    ..desktopPaper = false;
  double width = 400;
  bool detail = false;

  void showDetail() => setState(() => detail = true);

  void resize(double value) => setState(() => width = value);

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: width,
      height: 600,
      child: widget.events == null
          ? River(m, key: ValueKey(detail), detail: detail)
          : WakeBackdrop(m, events: widget.events),
    ),
  );

  @override
  void dispose() {
    m.dispose();
    super.dispose();
  }
}

Future<void> verify() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    exit(1);
  };
  final owner = GlobalKey<_OwnerState>();
  final live = <ui.Image>{};
  final fullSize = <ui.Image>{};
  var fullSizeCreated = 0;
  var focusCreated = 0;
  final created = ui.Image.onCreate, disposed = ui.Image.onDispose;
  ui.Image.onCreate = (im) {
    if (im.width == 2048 && im.height == 2048) {
      fullSize.add(im);
      fullSizeCreated++;
    }
    if (im.width == im.height && im.width <= 1280) {
      live.add(im);
      focusCreated++;
    }
    created?.call(im);
  };
  ui.Image.onDispose = (im) {
    fullSize.remove(im);
    live.remove(im);
    disposed?.call(im);
  };
  void expect(int count, String phase) {
    if (live.length != count) {
      throw StateError(
        '$phase expected $count cached layers, got ${live.length}',
      );
    }
  }

  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: _Owner(key: owner),
    ),
  );
  await binding.endOfFrame;
  final state = owner.currentState!, m = state.m;
  Future<void> frame(PageId page, double value) async {
    m.jump(page, value);
    await binding.endOfFrame;
  }

  for (var i = 0; i < 120 && live.length < 3; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
  expect(3, 'home');
  final original = {...live};
  await frame(PageId.today, .35);
  await frame(PageId.search, .25);
  await frame(PageId.drawer, .65);
  await frame(PageId.home, 0);
  if (!live.containsAll(original))
    throw StateError('panel changes rebuilt focus');
  m.sun = .7;
  await frame(PageId.home, 0);
  expect(3, 'lighting');
  if (live.intersection(original).length != 1) {
    throw StateError('only the two shadowed planes should change');
  }
  m.shadows = false;
  final withShadows = fullSize.length;
  await frame(PageId.home, 0);
  expect(3, 'shadows off');
  if (fullSize.length != withShadows - 2) {
    throw StateError('shadows off retained full-size intermediates');
  }
  final beforeResize = {...live};
  state.resize(320);
  await binding.endOfFrame;
  expect(3, 'resize');
  if (live.intersection(beforeResize).isNotEmpty)
    throw StateError('stale size');
  m.near = false;
  await frame(PageId.home, 0);
  expect(3, 'focus off grace');
  m.near = true;
  await frame(PageId.home, 0);
  expect(3, 'focus restored without rebuild');
  m.near = false;
  await frame(PageId.home, 0);
  await Future<void>.delayed(const Duration(milliseconds: 3100));
  expect(0, 'focus released after grace');
  m.near = true;
  await frame(PageId.home, 0);
  expect(3, 'focus recreated after expiry');
  binding.handleMemoryPressure();
  expect(0, 'memory pressure');
  await frame(PageId.home, 0);
  expect(3, 'recovery');
  final ibuki = {...live};
  m.swipeCharacter = true;
  await frame(PageId.home, 0);
  for (var i = 0; i < 120 && live.length < 6; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
  expect(6, 'prewarmed characters');
  if (!live.containsAll(ibuki)) {
    throw StateError('prewarming rebuilt the active character');
  }
  m.shadows = true;
  await frame(PageId.home, 0);
  final activeSize = fullSize.length;
  final warmed = {...live};
  final before = focusCreated;
  await frame(PageId.today, .2);
  await frame(PageId.today, .4);
  await frame(PageId.today, 1);
  await frame(PageId.today, .3);
  await frame(PageId.home, 0);
  await frame(PageId.character, .1);
  await frame(PageId.character, .6);
  if (focusCreated != before || !live.containsAll(warmed)) {
    throw StateError(
      'warmed animation created ${focusCreated - before} layers',
    );
  }
  m.botan = true;
  await frame(PageId.home, 0);
  await Future<void>.delayed(const Duration(milliseconds: 40));
  final botan = {...live};
  if (botan.length != 6 || !botan.containsAll(warmed)) {
    throw StateError('character swap rebuilt its prepared layers');
  }
  if (fullSize.length != activeSize - 2) {
    throw StateError('standby retained full-size intermediates');
  }
  final beforeReturn = fullSizeCreated;
  await frame(PageId.today, .5);
  await frame(PageId.search, .5);
  await frame(PageId.drawer, .75);
  await frame(PageId.edition, .5);
  await frame(PageId.home, 0);
  expect(6, 'Botan panels');
  if (!live.containsAll(botan)) throw StateError('Botan rebuilt focus');
  await frame(PageId.character, .3);
  m.botan = false;
  await frame(PageId.home, 0);
  expect(6, 'Ibuki with swipe enabled');
  if (fullSizeCreated != beforeReturn || focusCreated != before) {
    throw StateError('return swipe regenerated prepared layers');
  }
  m.canopy = .3;
  await frame(PageId.home, 0);
  if (live.intersection(warmed).length != 4) {
    throw StateError('canopy change should replace only two lit layers');
  }
  binding.handleMemoryPressure();
  expect(0, 'dual memory pressure');
  await frame(PageId.home, 0);
  expect(6, 'dual recovery');
  m.swipeCharacter = false;
  await frame(PageId.home, 0);
  expect(3, 'Ibuki with swipe disabled');
  // The detail strip loads 2 + 4 source planes. Only the first Ibuki
  // plane and first three Botan planes should acquire a blurred copy.
  m.swipeCharacter = true;
  state.showDetail();
  await binding.endOfFrame;
  for (var i = 0; i < 120 && live.length < 10; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
  expect(10, 'detail standby');
  late RenderBox detailBox, viewport;
  CustomPainter detailPainter() {
    CustomPainter? found;
    void visit(Element e) {
      if (e.widget is Offstage && (e.widget as Offstage).offstage) return;
      if (e.widget is River) viewport = e.findRenderObject()! as RenderBox;
      if (e.widget case CustomPaint(painter: final painter?)) {
        found = painter;
        detailBox = e.findRenderObject()! as RenderBox;
      }
      e.visitChildren(visit);
    }

    visit(owner.currentContext! as Element);
    return found!;
  }

  final detailCreated = focusCreated;
  final resting = detailPainter();
  for (final page in [PageId.edition, PageId.drawer, PageId.search]) {
    await frame(page, .12);
    if (detailPainter().shouldRepaint(resting)) {
      throw StateError('Unchanged detail repainted during $page');
    }
  }
  m.indexSplit = 1;
  await frame(PageId.drawer, .2);
  if (!detailPainter().shouldRepaint(resting)) {
    throw StateError('Changed parallax ignored');
  }
  m.indexSplit = 0;
  for (final w in [.2, .65, 1.0, 1.7, .5, 0.0]) {
    await frame(PageId.today, w);
    if (detailPainter().shouldRepaint(resting)) {
      throw StateError('Today repainted the detail just to zoom it');
    }
    final rect = Framing(m).detailScene(m.botan);
    final origin = detailBox.localToGlobal(Offset.zero, ancestor: viewport);
    final end = detailBox.localToGlobal(
      detailBox.size.bottomRight(Offset.zero),
      ancestor: viewport,
    );
    if ((origin - rect.topLeft).distance > .001 ||
        (end - rect.bottomRight).distance > .001) {
      throw StateError('Today lost its detail framing at $w');
    }
  }
  await frame(PageId.home, 0);
  await frame(PageId.character, .35);
  m.botan = true;
  await frame(PageId.home, 0);
  for (final w in [.1, .5, 1.0, 1.5, 2.0, .4]) {
    await frame(PageId.today, w);
  }
  await frame(PageId.home, 0);
  if (focusCreated != detailCreated) {
    throw StateError('detail animation regenerated blur');
  }
  binding.handleMemoryPressure();
  expect(6, 'detail sources after pressure');
  await frame(PageId.home, 0);
  expect(10, 'detail recovery');
  m.swipeCharacter = false;
  await frame(PageId.home, 0);
  expect(7, 'Botan detail only');
  runApp(const SizedBox.shrink());
  await binding.endOfFrame;
  expect(0, 'dispose');
  if (fullSize.isNotEmpty) throw StateError('full-size images leaked');
}
