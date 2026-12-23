import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';
import 'package:launcher_sdk/launcher_sdk.dart';
import 'package:launcher_runtime/launcher_runtime.dart';

import 'palette.dart';
import 'paper_effects.dart';

// Folio deliberately returns to the cover at screen-off. USER_PRESENT also
// handles a missed screen-off. Losing focus or opening Recents is unrelated.
bool resetsCover(ScreenEvent event) =>
    event.action == ScreenAction.screenOff ||
    (event.action == ScreenAction.screenOn && event.keyguardLocked == true) ||
    event.action == ScreenAction.userPresent;

enum PageId { home, drawer, search, today, edition, switching, character }

Offset interpolatePose(Offset from, Offset to, int elapsedUs, int spanUs) {
  if (spanUs <= 0 || elapsedUs >= spanUs) return to;
  if (elapsedUs <= 0) return from;
  return Offset.lerp(from, to, elapsedUs / spanUs)!;
}

/// Both engines evaluate this curve in Android CLOCK_BOOTTIME. Only a drag
/// needs a stream of positions. A release is one time-stamped segment.
class Motion extends ChangeNotifier with WidgetsBindingObserver {
  Motion(
    this.wallpaper,
    TickerProvider owner, {
    VoidCallback? onHome,
    Future<void> Function()? onConfiguration,
  }) {
    poseTick = owner.createTicker((_) => _frame());
    tick = owner.createTicker((_) => _advance(tickFrame: true));
    session = wallpaper && LauncherHost.available
        ? DesktopSession.wallpaper(
            gate: _readiness,
            surfaces: LiveWallpaper.events
                .where((event) => event.method == 'state')
                .map((event) => event.arguments),
            current: LiveWallpaper.current,
            onError: (error) => debugPrint('FOLIO wallpaper state $error'),
            onVisibility: _setVisible,
            onSurface: _surfaceChanged,
          )
        : DesktopSession(onVisibility: _setVisible);
    if (!wallpaper && LauncherHost.available) {
      session.bindDesktop(
        listen: LauncherHost.listenToDesktop,
        stop: LauncherHost.stopListening,
        onHome: onHome ?? closePanel,
        onConfiguration: onConfiguration,
      );
    }
    WidgetsBinding.instance.addObserver(this);
    if (LauncherHost.available) {
      _connect();
      if (wallpaper) {
        _loadStandalone();
      } else {
        _sense();
      }
    }
  }
  final bool wallpaper;
  bool desktopPaper = true, desktopBubbles = false;
  PaperTexture paperTexture = PaperTexture.foil;
  bool _locked = false;
  late final effects = ValueNotifier<PaperSettings>(_effectSettings);
  PaperSettings get _effectSettings {
    // A hidden launcher (recents, another app) still owns the background.
    // Only a lock or standalone wallpaper should override its preferences.
    final outside = wallpaper && (_locked || (_paperFlags == null && !paired));
    return (
      visible: visible,
      paper: outside || desktopPaper,
      texture: paperTexture,
      bubbles: outside || desktopBubbles,
    );
  }

  // Keep visual preferences out of the high-frequency pose buffer. A state
  // topic is replayed when the wallpaper reconnects, including after sleep.
  static final _paperTopic = LayerTopic<int>(
    'folio01b.paper.v1',
    LayerCodec((value) => value, (value) => value as int),
  );
  // Non-retained focus signal. Some phones keep the same surface visible
  // across unlock without sending a wallpaper command.
  static final _focusTopic = LayerTopic<int>(
    'folio01b.focus.v1',
    LayerCodec((value) => value, (value) => value as int),
  );
  int? _paperFlags;
  void syncPaper() {
    effects.value = _effectSettings;
    if (wallpaper || !LauncherHost.available) return;
    final flags =
        (desktopPaper ? 1 : 0) |
        (desktopBubbles ? 2 : 0) |
        (paperTexture == PaperTexture.cotton ? 4 : 0);
    if (flags == _paperFlags) return;
    _paperFlags = flags;
    unawaited(_paperTopic.publish(flags));
  }

  int _lockRevision = 0;
  Future<void> _checkKeyguard() async {
    if (_dead || !_locked) return;
    final revision = _lockRevision;
    try {
      final state = await LiveWallpaper.currentState();
      if (!_dead &&
          revision == _lockRevision &&
          state?.keyguardLocked == false) {
        _lockChanged(false);
      }
    } catch (error) {
      debugPrint('FOLIO wallpaper state $error');
    }
  }

  void _lockChanged(bool locked) {
    _lockRevision++;
    if (_locked == locked) return;
    _locked = locked;
    syncPaper();
  }

  late final DesktopSession session;
  late final Ticker tick, poseTick;
  late final _clock = SessionClock(LayerClock.nowNs);
  bool _dead = false, visible = true, paired = false;
  bool near = false, shadows = true;
  double amount = .82, sun = .22;
  double indexSplit = 0, searchSplit = 0;
  bool botan = false;
  bool swipeCharacter = false;
  bool get changingCharacter => page == PageId.character;
  double get characterProgress =>
      changingCharacter ? position.clamp(0.0, 1.0) : 0;
  VoidCallback? onCharacterChanged;

  void _finishCharacter(double goal) {
    final changed = goal == 1;
    if (changed) botan = !botan;
    page = PageId.home;
    start = target = position = 0;
    duration = 0;
    if (changed && !wallpaper) onCharacterChanged?.call();
  }

  double canopy = .75;
  void restoreArtwork(Map data) {
    if (!wallpaper || _paperFlags == null) {
      desktopPaper = data['desktopPaper'] != false;
      desktopBubbles = data['desktopBubbles'] == true;
      paperTexture = data['paperTexture'] == PaperTexture.cotton.name
          ? PaperTexture.cotton
          : PaperTexture.foil;
    }
    swipeCharacter = data['swipeCharacter'] == true;
    botan = data['character'] == 'botan';
    final v = data['canopy'];
    canopy = v is num && v.isFinite ? v.toDouble().clamp(0, 1) : .75;
  }

  double speed = 1.25;
  void restoreSplits(Map prefs) {
    double read(String key) {
      final value = prefs[key] ?? prefs['split'];
      return value is num && value.isFinite ? value.toDouble().clamp(-1, 1) : 0;
    }

    indexSplit = read('indexSplit');
    searchSplit = read('searchSplit');
  }

  final tilt = ValueNotifier<Offset>(Offset.zero);
  double _baseX = 0, _baseY = 0, _filteredX = 0, _filteredY = 0;

  bool _zero = true;
  late final _lease = SensorLease<SensorSample>(
    wallpaper: wallpaper,
    watch: (type, {required hz}) =>
        LauncherSensors.watch(type, hz: hz, adaptive: true),
    onSample: _sample,
    onReset: _resetPose,
    onError: (error) => debugPrint('FOLIO sensor $error'),
  );
  final listeners = <StreamSubscription>[];
  static final _topic = LayerTopic<Float64List>(
    'folio01b.state.v8',
    LayerCodec((s) => s, (v) => v as Float64List),
  );
  static final _ready = LayerTopic<bool>(
    'folio01b.ready.v8',
    LayerCodec((s) => s, (v) => v == true),
  );
  LayerSession? _link;
  final payload = Float64List(21);
  PageId page = PageId.home;
  double position = 0, start = 0, target = 0;
  int began = 0, duration = 0;
  bool get running => duration != 0;
  int get now => _clock.nowUs;
  int get _frameUs => _clock.shared ? LayerClock.frameUs(now) : now;
  LayerFrames get _frames => (
    schedule: SchedulerBinding.instance.scheduleFrameCallback,
    cancel: SchedulerBinding.instance.cancelFrameCallbackWithId,
  );
  late final _dragFrames = FramePump(
    frames: _frames,
    sample: (dirty) {
      if (dirty) notifyListeners();
      return dirty;
    },
  );

  Future<void> _calibrate() async {
    if (!LauncherHost.available || !_clock.shared || LayerClock.stepped) return;
    try {
      await LayerClock.calibrate();
    } catch (error) {
      debugPrint('FOLIO frame clock $error');
    }
  }

  static const rates = [15, 30, 60, 90, 120];
  static const defaultHz = 30;
  int sensorHz = defaultHz;
  int _sampleNs = 0;
  final _readiness = WallpaperGate();
  final displayRotation = ValueNotifier<int>(0);
  bool _wasLinked = false;
  bool _previewBackground = false;
  bool samsungWake = false;
  bool get localRiver =>
      !_previewBackground && !paired && (visible || !_wasLinked);

  void _setPreviewBackground(bool active) {
    if (_dead || _previewBackground == active) return;
    _previewBackground = active;
    notifyListeners();
  }

  Offset _from = Offset.zero, _to = Offset.zero;
  Offset? _pending;
  int _at = 0, _span = 0, _pendingAt = 0;
  double get x => tilt.value.dx;
  double get y => tilt.value.dy;

  void restoreRate(Object? value) {
    sensorHz = value is int && rates.contains(value) ? value : defaultHz;
  }

  bool _receivedColor = false;
  Future<void> _reportColor(ThemeChoice choice) async {
    if (_dead) return;
    try {
      await LiveWallpaper.color(choice.color, style: choice.style);
    } catch (e) {
      debugPrint('FOLIO palette $e');
    }
  }

  Future<void> _loadStandalone() async {
    Map prefs = const {};
    try {
      final raw = (await const LauncherStorage.profile().read(
        keys: ['folio.v1'],
      )).values['folio.v1'];
      if (raw is String) prefs = jsonDecode(raw) as Map;
      if (_dead || _wasLinked) return;
      if (raw is String) {
        restoreRate(prefs['sensorHz']);
        restoreSplits(prefs);
        restoreArtwork(prefs);
        syncPaper();
        amount = (prefs['amount'] as num).toDouble().clamp(0, 1);
        sun = (prefs['sun'] as num).toDouble().clamp(-1, 1);
        near = prefs['near'] == true;
        shadows = prefs['shadow'] != false;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('FOLIO wallpaper preferences $e');
    } finally {
      // A live update can arrive while the stored profile is still loading.
      if (!_receivedColor) _reportColor(FolioPalette.lastApplied(prefs));
    }
    if (!_dead) _sense();
  }

  void markPainted() {
    if (_dead || !wallpaper) return;
    _readiness.artworkPainted();
    _publishReady();
  }

  void _publishReady({bool reconnect = false}) {
    final value = _readiness.update(visible: visible, reconnect: reconnect);
    if (value != null) unawaited(_ready.publish(value));
  }

  void resetWallpaperCover() {
    if (_dead ||
        !wallpaper ||
        (page == PageId.home && position == 0 && !running))
      return;
    _cancelHome();
    _resetPanel();
    notifyListeners();
  }

  void _surfaceChanged(Map state) {
    final surface = LiveWallpaperState(state);
    if (!surface.preview && surface.keyguardLocked != null) {
      _lockChanged(surface.keyguardLocked! && surface.isLockWallpaper != false);
      if (_locked) resetWallpaperCover();
    }
    final rotation = state['rotation'];
    if (rotation is int && rotation >= 0 && rotation <= 3) {
      displayRotation.value = rotation;
    }
    _publishReady();
  }

  void _sense() {
    if (_dead || !LauncherHost.available) return;
    unawaited(
      _lease.update(
        visible: visible,
        paired: paired,
        hz: amount > 0 ? sensorHz.toDouble() : 0,
      ),
    );
  }

  bool _holdingPose = false;

  // The static cover has no parallax. Give both renderers that same pose
  // until the fade ends, then rebase to the current grip on the first sample.
  void holdWakePose(bool hold) {
    if (_dead || wallpaper || _holdingPose == hold) return;
    _holdingPose = hold;
    if (hold) tilt.value = Offset.zero;
    _resetPose();
    if (hold) _send(force: true);
  }

  void _sample(SensorSample s) {
    if (_dead || _holdingPose || !visible || s.values.length < 2) return;
    final v = s.values;
    if (!v[0].isFinite || !v[1].isFinite) return;
    if (_zero) {
      _filteredX = x;
      _filteredY = y;
      _baseX = v[0] + x * 3;
      _baseY = v[1] - y * 3;
      _zero = false;
    }
    final dt = _sampleNs == 0
        ? 1 / sensorHz
        : ((s.timestampNs - _sampleNs) / 1e9).clamp(0.0, .12);
    _sampleNs = s.timestampNs;
    final gain = 1 - math.exp(-dt / .045);
    final nx = ((_baseX - v[0]) / 3).clamp(-1.0, 1.0);
    final ny = ((v[1] - _baseY) / 3).clamp(-1.0, 1.0);
    _filteredX += (nx - _filteredX) * gain;
    _filteredY += (ny - _filteredY) * gain;
    final next = Offset(_filteredX, _filteredY);
    if ((next - (_pending ?? _to)).distanceSquared < .000036) return;
    _pending = next;
    _pendingAt = now;
    if (!poseTick.isActive) poseTick.start();
  }

  // Publish at most one segment per vsync. Intermediate frames only repaint
  // the images. Both surfaces sample the same line in CLOCK_BOOTTIME.
  static const fadeFactor = 1.65;
  bool get _covered =>
      wallpaper &&
      paired &&
      (page == PageId.today || page == PageId.search) &&
      position * fadeFactor >= 1;

  void _frame() {
    if (!visible) return;
    if (_covered) {
      poseTick.stop();
      return;
    }
    final pending = _pending;
    if (pending != null) {
      _pending = null;
      _from = interpolatePose(_from, _to, _pendingAt - _at, _span);
      _to = pending;
      _at = _pendingAt;
      _span = (1100000 / sensorHz).round().clamp(18000, 75000);
      _send();
    }
    final elapsed = _frameUs - _at;
    tilt.value = interpolatePose(_from, _to, elapsed, _span);
    if (elapsed >= _span || _from == _to) {
      poseTick.stop();
    } else if (!poseTick.isActive) {
      poseTick.start();
    }
  }

  void _resetPose() {
    _sampleNs = 0;
    _pending = null;

    _zero = true;
    poseTick.stop();
    _from = _to = tilt.value;
    _span = 0;
  }

  void _peer(bool online) {
    if (_dead || paired == online) return;
    paired = online;
    _wasLinked |= online;
    syncPaper();
    debugPrint('FOLIO paired=$online wallpaper=$wallpaper');
    if (wallpaper) {
      if (!online) {
        tick.stop();
        duration = 0;
      } else {
        _resetPose();
        unawaited(_checkKeyguard());
      }
      _sense();
    }
    notifyListeners();
  }

  Future<void> _connect() async {
    unawaited(_calibrate());
    final ipc = LayerIpc.instance;
    if (wallpaper) {
      listeners.add(
        LiveWallpaper.screenEvents.listen((event) {
          if (event.action == ScreenAction.screenOff) {
            _lockChanged(true);
          } else if (event.action == ScreenAction.userPresent) {
            _lockChanged(false);
          } else if (event.action == ScreenAction.screenOn) {
            _lockChanged(event.keyguardLocked ?? true);
          }
          if (resetsCover(event)) resetWallpaperCover();
        }),
      );
      listeners.add(
        _focusTopic.watch().listen((_) => unawaited(_checkKeyguard())),
      );
      listeners.add(
        _paperTopic.watch().listen((flags) {
          if (_dead) return;
          _paperFlags = flags;
          desktopPaper = flags & 1 != 0;
          desktopBubbles = flags & 2 != 0;
          paperTexture = flags & 4 != 0
              ? PaperTexture.cotton
              : PaperTexture.foil;
          syncPaper();
        }),
      );
      listeners.add(
        LiveWallpaper.commands.listen((command) {
          if (!command.preview &&
              command.action == 'android.wallpaper.keyguardgoingaway') {
            _lockChanged(false);
            resetWallpaperCover();
          }
        }),
      );
      listeners.add(
        FolioPalette.topic.watch().listen((color) {
          _receivedColor = true;
          _reportColor(color);
        }),
      );
    } else {
      listeners.add(
        LiveWallpaper.screenEvents.listen((event) {
          if (event.action == ScreenAction.desktopFocus &&
              event.keyguardLocked == false) {
            unawaited(_focusTopic.emit(event.elapsedNs));
          }
        }),
      );
      listeners.add(
        LiveWallpaper.events.listen((event) {
          if (event.method == 'previewBackground') {
            _setPreviewBackground(event.arguments == true);
          }
        }),
      );
      listeners.add(
        _ready.watch().listen((ok) {
          _peer(ok);
          if (ok) _send(force: true);
        }),
      );
    }
    syncPaper();
    final link = _link = LayerSession(
      clock: _clock,
      fields: payload.length,
      connections: ipc.connection,
      openBuffer: _openBuffer,
      onError: (error) => debugPrint('FOLIO layer $error'),
      onDisconnect: () {
        if (wallpaper) _paperFlags = null;
        _peer(false);
        if (wallpaper) syncPaper();
      },
      onReconnect: wallpaper ? () => _publishReady(reconnect: true) : null,
      snapshot: wallpaper ? null : _snapshot,
      publish: wallpaper ? null : _topic.emit,
      messages: wallpaper ? _topic.watch() : null,
      frames: wallpaper ? _frames : null,
      continuous: wallpaper
          ? null
          : () => _dragFrames.active && !LayerClock.stepped,
      valid: _valid,
      receive: wallpaper ? _accept : null,
    );
    link.setVisible(visible);
    var shared = false;
    try {
      final info = await LayerBuffer.capabilities();
      if (_dead) return;
      if (!wallpaper) {
        samsungWake = info['folioSamsung'] == true;
        _setPreviewBackground(info['previewBackground'] == true);
        if (samsungWake) notifyListeners();
      }
      shared = info['shared'] == true;
    } catch (error) {
      debugPrint('FOLIO layer capabilities $error');
    }
    if (!_dead) {
      await link.start(connected: ipc.connected, preferShared: shared);
    }
  }

  Future<LayerPort> _openBuffer(bool shared, int bytes) async {
    final b = await LayerBuffer.open(
      name: 'folio01b.camera.v8',
      writer: LayerRole.launcher,
      recordBytes: bytes,
      transport: shared ? LayerTransport.shared : LayerTransport.binary,
    );
    final input = Float64List(bytes ~/ Float64List.bytesPerElement);
    return LayerPort(
      online: () => b.state == LayerConnection.online,
      connections: b.connection.map((s) => s == LayerConnection.online),
      changes: b.changes,
      setPolling: b.shared && !b.isWriter ? b.setFramePolling : null,
      read: () => b.readInto(input).updated ? input : null,
      write: (packet) => b.write(packet) > 0,
      close: b.close,
    );
  }

  bool _valid(Float64List a) {
    if (a[0] < 0 ||
        a[0] >= PageId.values.length ||
        a[0] != a[0].truncateToDouble())
      return false;
    if (a[1] < 0 ||
        a[1] > 2 ||
        a[2] < 0 ||
        a[2] > 2 ||
        a[3] < 0 ||
        a[3] > 2 ||
        a[5] < 0 ||
        a[5] > 1000000 ||
        a[6].abs() > 1 ||
        a[7].abs() > 1 ||
        a[8] < 0 ||
        a[8] > 1 ||
        a[9].abs() > 1 ||
        a[12].abs() > 1 ||
        a[13].abs() > 1 ||
        a[15] < 0 ||
        a[15] > 100000 ||
        a[16].abs() > 1 ||
        a[17].abs() > 1 ||
        (a[20] != 0 && a[20] != 1) ||
        (a[18] != 0 && a[18] != 1) ||
        a[19] < 0 ||
        a[19] > 1 ||
        (a[11] != 0 && a[11] != 1))
      return false;
    return true;
  }

  void _accept(Float64List a, bool synchronized) {
    if (_dead) return;
    final route = PageId.values[a[0].toInt()];
    final waking = !paired;
    _peer(a[11] == 1);
    if (!paired) {
      // The final hidden packet can also be the only frame at rest. Keep
      // standalone tilt, but don't leave the artwork in a half-closed panel.
      if (route == PageId.home &&
          a[1] == 0 &&
          a[5] == 0 &&
          (page != PageId.home || position != 0 || running)) {
        _resetPanel();
        notifyListeners();
      }
      return;
    }
    final changed =
        waking ||
        route != page ||
        (!running && a[1] != position) ||
        a[4] != began ||
        a[5] != duration ||
        a[8] != amount ||
        a[9] != sun ||
        a[16] != indexSplit ||
        a[17] != searchSplit ||
        (a[20] == 1) != swipeCharacter ||
        (a[18] == 1) != botan ||
        a[19] != canopy ||
        near != a[10].toInt().isOdd ||
        shadows != (a[10] >= 2);
    _from = Offset(a[6], a[7]);
    _to = Offset(a[12], a[13]);
    _span = a[15].toInt();
    _at = synchronized && (now - a[14]).abs() < 10000000 ? a[14].toInt() : now;
    if (!changed) {
      _frame();
      return;
    }
    page = route;
    position = a[1].clamp(0, 2);
    start = a[2];
    target = a[3];
    began = a[4].toInt();
    duration = synchronized ? a[5].toInt() : 0;
    amount = a[8];
    sun = a[9];
    indexSplit = a[16];
    searchSplit = a[17];
    swipeCharacter = a[20] == 1;
    botan = a[18] == 1;
    canopy = a[19];
    near = a[10].toInt().isOdd;
    shadows = a[10] >= 2;
    _frame();
    _advance();
  }

  void _send({bool force = false}) {
    if (wallpaper || _dead || !LauncherHost.available) return;
    final link = _link;
    if (link == null || (!force && !link.buffered && !paired)) return;
    link.send();
  }

  Float64List _snapshot() {
    payload[0] = page.index.toDouble();
    payload[1] = position;
    payload[2] = start;
    payload[3] = target;
    payload[4] = began.toDouble();
    payload[5] = duration.toDouble();
    payload[6] = _from.dx;
    payload[7] = _from.dy;
    payload[8] = amount;
    payload[9] = sun;
    payload[10] = (near ? 1.0 : 0) + (shadows ? 2 : 0);
    payload[11] = visible ? 1.0 : 0;
    payload[12] = _to.dx;
    payload[13] = _to.dy;
    payload[14] = _at.toDouble();
    payload[15] = _span.toDouble();
    payload[16] = indexSplit;
    payload[17] = searchSplit;
    payload[18] = botan ? 1.0 : 0.0;
    payload[19] = canopy;
    payload[20] = swipeCharacter ? 1.0 : 0.0;
    return payload;
  }

  void refresh() {
    syncPaper();
    _sense();
    notifyListeners();
    _send(force: true);
  }

  void _advance({bool tickFrame = false}) {
    if (!visible) return;
    final wasCovered = _covered;
    if (running) {
      final t = ((_frameUs - began) / duration).clamp(0.0, 1.0), u = 1 - t;
      // A Today return moves the detail edge through 86% of the display.
      // Ease into that travel rather than spending the first frames at peak speed.
      final progress = page == PageId.today && target == 0
          ? t * (.6 + t * (1.8 - 1.4 * t))
          : 1 - u * u * u * (1 + 1.5 * t);
      position = start + (target - start) * progress;
      if (t >= 1) {
        duration = 0;
        position = target;
        if (changingCharacter) {
          _finishCharacter(target);
        } else if (page == PageId.switching) {
          page = target == 1 ? PageId.search : PageId.drawer;
          position = 1;
        } else if (position == 0) {
          if (wallpaper) {
            page = PageId.home;
          } else {
            _finishHome?.call();
          }
        }
        if (!wallpaper) debugPrint('FOLIO settled ${page.name} $position');
      }
    }
    // Once fully covered, the paired writer will deliver the final state
    // or the reversal. Keep ticking on the way back to reveal on time.
    final animate = running && !(_covered && target >= position);
    if (!animate) {
      tick.stop();
    } else {
      if (!tick.isActive) tick.start();
    }
    if (wasCovered && !_covered) _frame();
    // Keep the shared clock running, but don't rebuild an invisible
    // illustration. Always paint the boundary crossings and new IPC state.
    if (tickFrame && wasCovered && _covered) return;
    notifyListeners();
    if (!wallpaper && (!running || _link?.buffered != true || !_clock.shared))
      _send();
  }

  // Publish the freshest position immediately for the other surface. Local
  // observers run at most once per frame. Release sees even an unpainted move.
  void dragTo(PageId route, double value) {
    if (!visible || LayerClock.stepped) return jump(route, value);
    if (!running && route == page && position == value) return;
    _positionAt(route, value);
    _dragFrames.wake();
    _send(force: true);
  }

  void jump(PageId route, double value) {
    _dragFrames.stop();
    _positionAt(route, value);
    refresh();
  }

  void _positionAt(PageId route, double value) {
    _cancelHome();
    tick.stop();
    duration = 0;
    page = route;
    position = value;
    target = value;
  }

  void switchPanel(PageId destination) {
    position = page == PageId.drawer ? 0 : 1;
    page = PageId.switching;
    settle(destination == PageId.search ? 1 : 0);
  }

  VoidCallback? _finishHome;
  late final _home = HomeCoordinator(
    animate: (finish) {
      _finishHome = finish;
      if (page == PageId.switching) {
        page = position < .5 ? PageId.drawer : PageId.search;
        position = 1;
      }
      _animate(0);
    },
    commit: () {
      _finishHome = null;
      _resetPanel();
    },
  );

  void _cancelHome() {
    _home.cancel();
    _finishHome = null;
  }

  void _resetPanel() {
    _dragFrames.stop();
    tick.stop();
    page = PageId.home;
    start = target = position = 0;
    duration = 0;
  }

  void closePanel() {
    _home.request();
    if (!visible) _send(force: true);
  }

  void settle(double value) {
    if (value == 0 && page != PageId.switching && !changingCharacter) {
      closePanel();
      return;
    }
    _cancelHome();
    _animate(value);
  }

  void _animate(double value) {
    _dragFrames.stop();
    start = position;
    target = value;
    began = now;
    duration =
        ((page == PageId.switching
                    ? 310000
                    : 235000 + 315000 * (target - start).abs().clamp(0, 1)) /
                speed)
            .round();
    if ((value - position).abs() < .001) {
      if (_finishHome != null) {
        _finishHome!();
        refresh();
        return;
      }
      if (changingCharacter) {
        tick.stop();
        _finishCharacter(value);
        refresh();
        return;
      }
      jump(value == 0 ? PageId.home : page, value);
      return;
    }
    refresh();
    _advance();
  }

  void _setVisible(bool v) {
    if (_dead || visible == v) return;
    if (!v && !wallpaper && changingCharacter && !running) settle(0);
    visible = v;
    syncPaper();
    if (!v) _dragFrames.stop();
    _link?.setVisible(v);
    if (v) unawaited(_calibrate());
    if (!wallpaper) _home.setVisible(v);
    if (v) {
      _sense();
      _advance();
    } else {
      _sense();
      _resetPose();
      tick.stop();
    }
    if (wallpaper) _publishReady();
    _send(force: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        session.resume();
      case AppLifecycleState.inactive:
        session.inactive();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        session.hide();
    }
  }

  @override
  void dispose() {
    _dragFrames.stop();
    _dead = true;
    WidgetsBinding.instance.removeObserver(this);
    session.dispose();
    _cancelHome();
    unawaited(_lease.close());
    for (final s in listeners) {
      s.cancel();
    }
    unawaited(_link?.close());
    poseTick.dispose();
    tilt.dispose();
    displayRotation.dispose();
    effects.dispose();
    tick.dispose();
    super.dispose();
  }
}
