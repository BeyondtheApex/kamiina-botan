import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';

import '../lib/folio/motion.dart';

class _Tickers implements TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  final m = Motion(false, _Tickers());
  void check(bool pass, String scenario) {
    if (!pass) throw StateError(scenario);
  }

  try {
    m.jump(PageId.drawer, .7);
    m.closePanel();
    final began = m.began;
    final start = m.start;
    m.didChangeAppLifecycleState(AppLifecycleState.inactive);
    m.closePanel();
    check(m.running && m.began == began && m.start == start, 'duplicate Home');
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    check(
      !m.running &&
          !m.tick.isActive &&
          m.page == PageId.home &&
          m.position == 0,
      'hidden midway',
    );
    m.didChangeAppLifecycleState(AppLifecycleState.paused);
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    var frames = 0;
    m.addListener(() => frames++);
    m.didChangeAppLifecycleState(AppLifecycleState.inactive);
    check(
      m.visible && frames == 1 && m.page == PageId.home,
      'first drawable state',
    );
    m.didChangeAppLifecycleState(AppLifecycleState.resumed);
    check(frames == 1, 'focus must not restart the transition');
    m.jump(PageId.search, 1);
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    m.didChangeAppLifecycleState(AppLifecycleState.inactive);
    check(m.page == PageId.search && m.position == 1, 'ordinary backgrounding keeps search open');
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    m.closePanel();
    check(m.page == PageId.home && !m.running, 'launch completes after hide');
    m.didChangeAppLifecycleState(AppLifecycleState.resumed);
    m.jump(PageId.search, 1);
    m.switchPanel(PageId.drawer);
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    check(m.page == PageId.switching, 'switch target zero means drawer');
    m.began = m.now - m.duration;
    m.didChangeAppLifecycleState(AppLifecycleState.inactive);
    check(
      m.page == PageId.drawer && m.position == 1,
      'switch resolves before focus',
    );
    m.closePanel();
    m.jump(PageId.drawer, .52);
    check(!m.tick.isActive && m.position == .52, 'drag takes over');
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    check(m.position == .52, 'cancelled return must not commit on hide');
    m.didChangeAppLifecycleState(AppLifecycleState.resumed);
    m.settle(0);
    m.closePanel();
    m.didChangeAppLifecycleState(AppLifecycleState.hidden);
    check(m.page == PageId.home && !m.running, 'new return after takeover');
    m.didChangeAppLifecycleState(AppLifecycleState.resumed);
    m.jump(PageId.search, .0001);
    m.closePanel();
    check(m.page == PageId.home && !m.running, 'commit without ticking');
    print('Folio lifecycle checks passed');
  } catch (error, stack) {
    print('$error\n$stack');
    exitCode = 1;
  } finally {
    m.dispose();
  }
  exit(exitCode);
}
