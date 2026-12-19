import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';
import 'package:launcher_sdk/launcher_sdk.dart';

import 'palette.dart';
import 'wallpaper_readiness.dart';

enum PageId { home, drawer, search, today, edition, switching, character }

Offset interpolatePose(Offset from, Offset to, int elapsedUs, int spanUs) {
  if (spanUs <= 0 || elapsedUs >= spanUs) return to;
  if (elapsedUs <= 0) return from;
  return Offset.lerp(from, to, elapsedUs / spanUs)!;
}

/// Both engines evaluate this curve in Android CLOCK_BOOTTIME. Only a drag
/// needs a stream of positions. A release is one time-stamped segment.
class Motion extends ChangeNotifier with WidgetsBindingObserver {
  Motion(this.wallpaper, TickerProvider owner) {
    poseTick = owner.createTicker((_) => _frame());
    tick = owner.createTicker((_) => _advance());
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
  late final Ticker tick, poseTick;
  final _local = Stopwatch()..start();
  bool _native = false, _dead = false, visible = true, paired = false;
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
  bool _useGravity = true;
  bool _zero = true;
  StreamSubscription<SensorSample>? sensor;
  final listeners = <StreamSubscription>[];
  static final _topic = LayerTopic<Float64List>(
    'folio01b.state.v6',
    LayerCodec((s) => s, (v) => v as Float64List),
  );
  static final _ready = LayerTopic<bool>(
    'folio01b.ready.v6',
    LayerCodec((s) => s, (v) => v == true),
  );
  LayerBuffer? pipe;
  final payload = Float64List(21);
  PageId page = PageId.home;
  double position = 0, start = 0, target = 0;
  int began = 0, duration = 0;
  bool get running => duration != 0;
  int get now =>
      _native ? LayerClock.nowNs() ~/ 1000 : _local.elapsedMicroseconds;

  static const rates = [15, 30, 60, 90, 120];
  static const defaultHz = 30;
  int sensorHz = defaultHz;
  int _boundHz = 0, _sampleNs = 0;
  final _readiness = WallpaperReadiness();
  final displayRotation = ValueNotifier<int>(0);
  bool _wasLinked = false;
  bool _receivedSurface = false;
  bool _previewBackground = false;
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

  void _surfaceChanged(Map state) {
    final v = state['visible'];
    if (_dead || v is! bool) return;
    _receivedSurface = true;
    final rotation = state['rotation'];
    if (rotation is int && rotation >= 0 && rotation <= 3) {
      displayRotation.value = rotation;
    }
    _readiness.surface(state);
    if (v == visible) {
      _publishReady();
    } else {
      _setVisible(v);
    }
  }

  Future<void> _initialSurface() async {
    try {
      final state = await LiveWallpaper.current();
      if (!_receivedSurface && state != null) _surfaceChanged(state);
    } catch (e) {
      debugPrint('FOLIO wallpaper state $e');
    }
  }

  void _sense() {
    if (_dead || !LauncherHost.available) return;
    if (!visible || amount <= 0 || (wallpaper && paired)) {
      _pauseSensor();
      return;
    }
    if (sensor != null && _boundHz == sensorHz) return;
    // Preserve the neutral pose when switching rates in Edition.
    if (sensor != null) _pauseSensor(reset: false);
    _boundHz = sensorHz;
    final type = _useGravity
        ? 'android.sensor.gravity'
        : 'android.sensor.accelerometer';
    sensor = LauncherSensors.watch(type, hz: sensorHz.toDouble()).listen(
      (s) {
        if (_dead || !visible || s.values.length < 2) return;
        final v = s.values;
        if (!v[0].isFinite || !v[1].isFinite) return;
        if (_zero) {
          debugPrint('FOLIO sensor $type ${sensorHz}Hz wallpaper=$wallpaper');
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
      },
      onError: (Object e) {
        debugPrint('FOLIO motion $e');
        if (!_useGravity || _dead) return;
        _useGravity = false;
        _pauseSensor();
        _sense();
      },
    );
  }

  // Publish at most one segment per vsync. Intermediate frames only repaint
  // the images. Both surfaces sample the same line in CLOCK_BOOTTIME.
  void _frame() {
    if (!visible) return;
    final pending = _pending;
    if (pending != null) {
      _pending = null;
      _from = interpolatePose(_from, _to, _pendingAt - _at, _span);
      _to = pending;
      _at = _pendingAt;
      _span = (1100000 / sensorHz).round().clamp(18000, 75000);
      _send();
    }
    final elapsed = now - _at;
    tilt.value = interpolatePose(_from, _to, elapsed, _span);
    if (elapsed >= _span || _from == _to) {
      poseTick.stop();
    } else if (!poseTick.isActive) {
      poseTick.start();
    }
  }

  void _pauseSensor({bool reset = true}) {
    if (sensor != null) {
      debugPrint('FOLIO sensor off wallpaper=$wallpaper');
      sensor!.cancel();
      sensor = null;
    }
    _sampleNs = 0;
    _pending = null;
    if (!reset) return;
    _zero = true;
    poseTick.stop();
    _from = _to = tilt.value;
    _span = 0;
  }

  void _peer(bool online) {
    if (_dead || paired == online) return;
    paired = online;
    _wasLinked |= online;
    debugPrint('FOLIO paired=$online wallpaper=$wallpaper');
    if (wallpaper) {
      if (online) {
        _pauseSensor();
      } else {
        // Keep the last pose while the local sensor establishes its baseline.
        tick.stop();
        duration = 0;
        _sense();
      }
    }
    notifyListeners();
  }

  Future<void> _connect() async {
    final ipc = LayerIpc.instance;
    listeners.add(
      ipc.connection.listen((v) {
        if (!v) _peer(false);
        if (v && wallpaper) _publishReady(reconnect: true);
        if (v && !wallpaper) _send(force: true);
      }),
    );
    if (wallpaper) {
      listeners.add(
        FolioPalette.topic.watch().listen((color) {
          _receivedColor = true;
          _reportColor(color);
        }),
      );
      listeners.add(
        _topic.watch().listen((data) {
          if (data.length == payload.length) _accept(data);
        }),
      );
      listeners.add(
        LiveWallpaper.events.listen((event) {
          if (event.method == 'state' && event.arguments is Map) {
            _surfaceChanged(event.arguments as Map);
          }
        }),
      );
      unawaited(_initialSurface());
    } else {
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
    try {
      final info = await LayerBuffer.capabilities();
      if (_dead) return;
      if (!wallpaper) _setPreviewBackground(info['previewBackground'] == true);
      final shared = info['shared'] == true;
      final b = await LayerBuffer.open(
        name: 'folio01b.camera.v6',
        writer: LayerRole.launcher,
        recordBytes: payload.lengthInBytes,
        transport: shared ? LayerTransport.shared : LayerTransport.binary,
      );
      if (_dead) {
        await b.close();
        return;
      }
      final delta = LayerClock.nowNs() ~/ 1000 - now;
      if (running) began += delta;
      _at += delta;
      _pendingAt += delta;
      _native = true;
      pipe = b;
      debugPrint(
        'FOLIO ${info['target']} shared=${b.shared} protocol=${info['protocol']}',
      );
      listeners.add(
        b.connection.listen((state) {
          debugPrint('FOLIO buffer $state');
          if (state == LayerConnection.online) {
            if (wallpaper) {
              _read();
            } else {
              _send(force: true);
            }
          }
        }),
      );
      if (wallpaper)
        listeners.add(
          b.changes.listen(
            (_) => _read(),
            onError: (Object e) => debugPrint('FOLIO read $e'),
          ),
        );
    } catch (e) {
      debugPrint('FOLIO topic fallback $e');
    }
    if (_dead) return;
    if (wallpaper) {
      _read();
    } else {
      _send(force: true);
    }
  }

  int count = 0;
  void _read() {
    final b = pipe;
    if (_dead || b == null || b.isWriter) return;
    final rec = b.readInto(payload);
    if (!rec.updated) return;
    if (count++ % 60 == 0 || payload[0] != page.index || payload[5] != duration)
      debugPrint(
        'FOLIO rx seq=${rec.sequence} ageUs=${rec.ageNs ~/ 1000} page=${payload[0]} p=${payload[1]}',
      );
    _accept(payload);
  }

  void _accept(Float64List a) {
    if (_dead ||
        !a.every((v) => v.isFinite) ||
        a[0] < 0 ||
        a[0] >= PageId.values.length)
      return;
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
      return;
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
    _at = _native && (now - a[14]).abs() < 10000000 ? a[14].toInt() : now;
    _frame();
    if (!changed) return;
    page = route;
    position = a[1].clamp(0, 2);
    start = a[2];
    target = a[3];
    began = a[4].toInt();
    duration = _native ? a[5].toInt() : 0;
    amount = a[8];
    sun = a[9];
    indexSplit = a[16];
    searchSplit = a[17];
    swipeCharacter = a[20] == 1;
    botan = a[18] == 1;
    canopy = a[19];
    near = a[10].toInt().isOdd;
    shadows = a[10] >= 2;
    _advance();
  }

  void _send({bool force = false}) {
    if (wallpaper || _dead || !LauncherHost.available) return;
    final b = pipe;
    if (!force && b?.state != LayerConnection.online && !paired) return;
    payload.setAll(0, [
      page.index.toDouble(),
      position,
      start,
      target,
      began.toDouble(),
      duration.toDouble(),
      _from.dx,
      _from.dy,
      amount,
      sun,
      (near ? 1.0 : 0) + (shadows ? 2 : 0),
      visible ? 1.0 : 0,
      _to.dx,
      _to.dy,
      _at.toDouble(),
      _span.toDouble(),
      indexSplit,
      searchSplit,
      botan ? 1.0 : 0.0,
      canopy,
      swipeCharacter ? 1.0 : 0.0,
    ]);
    if (b != null && b.state == LayerConnection.online) {
      if (b.write(payload) > 0) return;
    }
    if (LayerIpc.instance.connected || force)
      _topic.publish(Float64List.fromList(payload));
  }

  void refresh() {
    _sense();
    notifyListeners();
    _send(force: true);
  }

  void _advance() {
    if (!visible) return;
    if (running) {
      final t = ((now - began) / duration).clamp(0.0, 1.0), u = 1 - t;
      position = start + (target - start) * (1 - u * u * u * (1 + 1.5 * t));
      if (t >= 1) {
        duration = 0;
        position = target;
        if (changingCharacter) {
          _finishCharacter(target);
        } else if (page == PageId.switching) {
          page = target == 1 ? PageId.search : PageId.drawer;
          position = 1;
        } else if (position == 0) {
          page = PageId.home;
        }
        if (!wallpaper) debugPrint('FOLIO settled ${page.name} $position');
      }
    }
    if (running && !tick.isActive) tick.start();
    if (!running && tick.isActive) tick.stop();
    notifyListeners();
    if (!wallpaper && (!running || pipe?.state != LayerConnection.online))
      _send();
  }

  void jump(PageId route, double value) {
    tick.stop();
    duration = 0;
    page = route;
    position = value;
    target = value;
    refresh();
  }

  void switchPanel(PageId destination) {
    position = page == PageId.drawer ? 0 : 1;
    page = PageId.switching;
    settle(destination == PageId.search ? 1 : 0);
  }

  bool get _closingPanel =>
      running && target == 0 && page != PageId.switching && !changingCharacter;

  void _resetPanel() {
    tick.stop();
    page = PageId.home;
    start = target = position = 0;
    duration = 0;
  }

  void closePanel() {
    // Launch completion and a HOME intent can request the same close.
    if (_closingPanel) return;
    if (!visible) {
      _resetPanel();
      _send(force: true);
      return;
    }
    if (page == PageId.switching) {
      page = position < .5 ? PageId.drawer : PageId.search;
      position = 1;
    }
    settle(0);
  }

  void settle(double value) {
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
    if (v) {
      _sense();
      _advance();
    } else {
      _pauseSensor();
      tick.stop();
      if (!wallpaper && _closingPanel) _resetPanel();
      if (wallpaper) _readiness.pause();
    }
    if (wallpaper) _publishReady();
    _send(force: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Flutter enables frames at inactive, before the window regains focus.
    // The wallpaper service supplies its own surface visibility.
    if (s == AppLifecycleState.inactive && wallpaper) return;
    _setVisible(
      s == AppLifecycleState.resumed || s == AppLifecycleState.inactive,
    );
  }

  @override
  void dispose() {
    _dead = true;
    WidgetsBinding.instance.removeObserver(this);
    _pauseSensor();
    for (final s in listeners) {
      s.cancel();
    }
    pipe?.close();
    poseTick.dispose();
    tilt.dispose();
    displayRotation.dispose();
    tick.dispose();
    super.dispose();
  }
}
