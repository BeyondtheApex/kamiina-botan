import 'dart:async';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:launcher_sdk/astc.dart';
import 'package:launcher_sdk/launcher_sdk.dart'
    show LiveWallpaper, ScreenAction, ScreenEvent;

import 'motion.dart';
import 'paper_effects.dart';

const riverTeal = Color(0xff548489);
const sakura = Color(0xffcc8599);
var riverBank = Color(0xffe8dfd2);
const pageHeight = 2600 / 3;
var paper = Color(0xfffffefa);
var ink = Color(0xff153c4c);
var rose = Color(0xffaa5565);

/// All measurements refer to the same paper, even when Android gives the two
/// surfaces a different pixel density.
class Framing {
  Framing(Motion m)
    : indexSplit = m.indexSplit,
      searchSplit = m.searchSplit,
      switching = m.page == PageId.switching,
      mix = m.page == PageId.switching ? m.position.clamp(0, 1) : 0,
      d = m.page == PageId.switching
          ? 1
          : m.page == PageId.drawer
          ? m.position
          : 0,
      w = m.page == PageId.today ? m.position.clamp(0, 1) : 0,
      extra = m.page == PageId.today ? (m.position - 1).clamp(0, 1) : 0,
      s = m.page == PageId.search ? m.position : 0,
      c = m.page == PageId.edition ? m.position : 0;
  final double d, w, extra, s, c, indexSplit, searchSplit, mix;
  final bool switching;
  Rect get sharedPanel => Rect.fromLTWH(
    0,
    0,
    drawerWidth + (searchWidth - drawerWidth) * mix,
    pageHeight,
  );
  double get drawerWidth => 236 + 24 * indexSplit;
  double get searchWidth => 272 + 24 * searchSplit;
  double get narrow => d * indexSplit.clamp(0, 1);
  double get verticalMotion => 1 - .65 * narrow;
  double get horizontalMotion => 1 - .4 * narrow;
  Rect get main => Rect.fromLTWH(
    0,
    324.8 * (1 - d - c) - 325 * w,
    400,
    354.4 + (pageHeight - 354.4) * d - 168 * c,
  );
  Rect get strip => switching
      ? Rect.fromLTRB(sharedPanel.right, 0, 400, pageHeight)
      : Rect.fromLTWH(
          355.55 - (355.55 - searchWidth) * s + 45 * d,
          0,
          44.45 + (355.55 - searchWidth) * s,
          285.2 + (pageHeight - 285.2) * s,
        );
  double get shelf => pageHeight * (1 - w) + 411 * w - 255 * extra;
  double get shelfHeight => pageHeight - 411 + 255 * extra;
  Rect get detail => Rect.fromLTWH(
    0,
    743.667 * (1 - w),
    148.1 + 251.9 * w,
    123 + 288 * w - 255 * extra,
  );
  // Pan and zoom the same painted detail during Today. Source planes
  // retain their home scale and the outer viewport clips the result.
  Rect detailScene(bool botan) {
    final side = _detailSide(botan, w);
    return botan
        ? Rect.fromLTWH(-243 + 196 * w, -81 + 61 * w, side, side)
        : Rect.fromLTWH(-47 - 11 * w, -171 + 94 * w - 70 * extra, side, side);
  }

  double get edition => pageHeight * (1 - c) + 186.4 * c;
  Rect get drawerPanel => switching
      ? sharedPanel
      : Rect.fromLTWH((d - 1) * drawerWidth, 0, drawerWidth, pageHeight);
  Rect get searchPanel =>
      Rect.fromLTWH((s - 1) * searchWidth, 0, searchWidth, pageHeight);
  // The wallpaper art and the launcher's cover share this cutout. The
  // paper and floating bubbles underneath continue across the whole screen.
  Rect get exposed => Rect.fromLTRB(
    math.max(drawerPanel.right, searchPanel.right),
    0,
    400,
    math.min(shelf, edition),
  );
  Rect get aperture => main.intersect(exposed);
  double get fade => switching ? 0 : ((s + w) * Motion.fadeFactor).clamp(0, 1);
  Rect get river => scene(false);
  Rect scene(bool botan) {
    if (botan) {
      final side = 436 + 510 * d + 16 * c - 26 * narrow;
      final x = -18 - 8 * c + d * (drawerWidth / 2 - 255) + 13 * narrow;
      return Rect.fromLTWH(x, main.top - 40.8 + 13 * narrow, side, side);
    }
    // The face occupies x=0.71–0.80 in the square art. Centre it inside
    // the exposed strip while retaining at least 29 units of vertical bleed.
    final side = 454 + 524 * d + 48 * c - 52 * narrow;
    final left =
        -27 -
        31 * c +
        d * ((400 + drawerWidth) / 2 - .754 * 978 + 27) +
        .754 * 52 * narrow;
    final top = main.top - 28 - 29 * d - 89 * c + 27 * narrow;
    return Rect.fromLTWH(left, top, side, side);
  }
}

class River extends StatelessWidget {
  const River(this.motion, {super.key, this.detail = false});
  final Motion motion;
  final bool detail;
  @override
  Widget build(BuildContext context) {
    final slide = CharacterSlide(
      motion,
      (botan) => _Scene(motion, detail, botan),
      viewportPixels: detail
          ? null
          : motion.wallpaper
          ? View.of(context).physicalSize.shortestSide
          : View.of(context).physicalSize.width,
    );
    // One opaque sheet spans the surface even between fractional slide frames.
    if (detail) return slide;
    return ColoredBox(
      color: paper,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PaperEffects(
            settings: motion.effects,
            dark: paper.computeLuminance() < .3,
          ),
          slide,
        ],
      ),
    );
  }
}

/// Both layers translate by the same fraction of their own viewport.
/// Keep the outgoing layer mounted through reversals, including the last frame.
class CharacterSlide extends StatelessWidget {
  const CharacterSlide(
    this.motion,
    this.scene, {
    super.key,
    this.viewportPixels,
  });
  final Motion motion;
  final Widget Function(bool) scene;
  final double? viewportPixels;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: motion,
    builder: (context, _) {
      final progress = motion.characterProgress;
      final width = viewportPixels;
      // Quantize the shared boundary once, never the two page edges separately.
      final offset = width != null && width > 0
          ? (progress * width).round() / width
          : progress;
      Widget layer(bool current) {
        final botan = current ? motion.botan : !motion.botan;
        return Offstage(
          key: ValueKey(botan),
          offstage: !current && offset == 0,
          child: FractionalTranslation(
            translation: Offset((current ? 0.0 : 1.0) - offset, 0),
            // Each scene has its own overscan for parallax. Clip it before
            // sliding so the incoming artwork cannot cover its neighbour.
            child: ClipRect(child: RepaintBoundary(child: scene(botan))),
          ),
        );
      }

      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            layer(true),
            if (motion.swipeCharacter || motion.changingCharacter) layer(false),
          ],
        ),
      );
    },
  );
}

class _Scene extends StatefulWidget {
  const _Scene(this.motion, this.detail, this.botan);
  final Motion motion;
  final bool detail;
  final bool botan;
  @override
  State<_Scene> createState() => _RiverState();
}

class _Lighting {
  final _cache = <int, ui.Image>{};
  final _focused =
      <int, ({ui.Image source, (double, double)? light, ui.Image image})>{};
  int generation = 0;
  (double, double)? _light;
  ui.Image obtain(
    int index,
    (double, double) light,
    ui.Image Function() render,
  ) {
    if (_light != light) {
      _clearShadows();
      _light = light;
    }
    return _cache.putIfAbsent(index, render);
  }

  // The background keeps its scale through Today and Search. Filter each
  // layer once in its own coordinates, before applying the live parallax.
  ui.Image focus(
    int index,
    ui.Image original,
    (double, double)? light,
    ui.Image Function(int) sourceFor,
    int pixels,
    double side,
    double blur,
  ) {
    final entry = _focused[index];
    if (entry != null) {
      if (identical(entry.source, original) &&
          entry.light == light &&
          entry.image.width == pixels) {
        return entry.image;
      }
      _focused.remove(index);
      entry.image.dispose();
    }
    // Look up the final image before allocating a full-size shadow plane.
    final source = sourceFor(index);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixels / side);
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      Rect.fromLTWH(0, 0, side, side),
      Paint()
        ..filterQuality = FilterQuality.low
        ..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
    );
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(pixels, pixels);
      _focused[index] = (source: original, light: light, image: image);
      return image;
    } finally {
      picture.dispose();
    }
  }

  void clearFocus() {
    for (final entry in _focused.values) {
      entry.image.dispose();
    }
    _focused.clear();
  }

  void _clearShadows() {
    for (final im in _cache.values) {
      im.dispose();
    }
    _cache.clear();
  }

  void dispose() {
    generation++;
    clearFocus();
    _clearShadows();
  }
}

Future<ui.Image> _plane(bool botan, int i, int? width) async {
  final path = 'assets/folio/${botan ? "botan" : "ibuki"}-$i.webp';
  final bytes = await rootBundle.load(path);
  final codec = await ui.instantiateImageCodec(
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    targetWidth: width,
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

// On One UI, fingerprint wake can fade the system wallpaper independently
// of HomeActivity, after the wallpaper has already reported a valid surface.
// Keep just the current cover crop, with the same lighting and a neutral pose.
class WakeBackdrop extends StatefulWidget {
  const WakeBackdrop(this.motion, {super.key, this.events});
  final Motion motion;
  final Stream<ScreenEvent>? events;
  @override
  State<WakeBackdrop> createState() => _WakeBackdropState();
}

typedef _CoverKey = (bool, bool, bool, double, double);

class _WakeBackdropState extends State<WakeBackdrop>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final _fade =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 180),
      )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && mounted && _armed) _clear();
      });
  late final StreamSubscription<ScreenEvent> _events;
  Timer? _prepare, _release;
  ui.Image? _crop;
  _CoverKey? _key;
  int _generation = 0;
  bool _armed = false;
  bool _paused = false;
  Motion get m => widget.motion;
  _CoverKey get _current => (m.botan, m.near, m.shadows, m.sun, m.canopy);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _events = (widget.events ?? LiveWallpaper.screenEvents).listen(_screen);
    _schedule();
  }

  @override
  void didUpdateWidget(WakeBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_armed && (m.page != PageId.home || _key != _current)) _cancel();
    _schedule();
  }

  void _screen(ScreenEvent event) {
    if (!mounted) return;
    if (event.action == ScreenAction.desktopPause) _paused = true;
    if (event.action == ScreenAction.desktopResume) _paused = false;
    if (event.action == ScreenAction.screenOff) {
      _cancel();
      if (_crop != null && _key == _current) {
        _fade.value = 1;
        _armed = true;
        debugPrint('FOLIO wake cover armed');
      } else {
        debugPrint('FOLIO wake cover not cached');
      }
      setState(() {});
    } else if (_armed &&
        _release == null &&
        (event.action == ScreenAction.desktopResume ||
            event.action == ScreenAction.screenOn ||
            event.action == ScreenAction.userPresent)) {
      // Start only once. A later USER_PRESENT must never replay the cover.
      debugPrint('FOLIO wake cover showing after ${event.action.name}');
      // On SM-S9480 the wallpaper leash remained transparent for up to
      // 887 ms after resume, long after the surface reported ready.
      _release = Timer(const Duration(milliseconds: 1100), () {
        if (!m.visible) return _clear();
        debugPrint('FOLIO wake cover fading');
        _fade.reverse();
      });
    }
  }

  void _cancel() {
    _armed = false;
    _release?.cancel();
    _release = null;
    _fade.stop();
  }

  void _clear() => setState(_cancel);

  void _schedule() {
    if (_key != null && _key != _current) _drop();
    if (_key != null ||
        _armed ||
        _prepare != null ||
        !m.paired ||
        !m.visible ||
        m.page != PageId.home)
      return;
    _prepare = Timer(const Duration(milliseconds: 900), () {
      _prepare = null;
      if (m.visible && m.paired && m.page == PageId.home && !_armed) {
        unawaited(_flatten());
      }
    });
  }

  Future<void> _flatten() async {
    final id = ++_generation;
    _key = _current;
    final images = <int, ui.Image>{};
    final lighting = _Lighting();
    final botan = m.botan;
    const width = 720;
    bool active() =>
        mounted &&
        id == _generation &&
        m.page == PageId.home &&
        m.visible &&
        m.paired &&
        _key == _current;
    try {
      for (var i = 0; i < 6; i++) {
        if (!active()) return;
        images[i] = await _plane(botan, i, width);
      }
      if (!active()) return;
      final rect = Framing(m).main;
      const scale = width / 400;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..translate(0, -rect.top * scale);
      _PaintRiver(m, false, images, lighting, botan, 1).draw(
        canvas,
        const Size(width * 1.0, pageHeight * scale),
        neutral: true,
      );
      final picture = recorder.endRecording();
      try {
        final crop = await picture.toImage(
          width,
          (rect.height * scale).round(),
        );
        if (!mounted || id != _generation || _key != _current) {
          crop.dispose();
        } else {
          _crop = crop;
          debugPrint('FOLIO wake cover prepared');
        }
      } finally {
        picture.dispose();
      }
    } catch (error) {
      debugPrint('FOLIO wake cover unavailable: $error');
    } finally {
      if (id == _generation && _crop == null) _key = null;
      for (final image in images.values) {
        image.dispose();
      }
      lighting.dispose();
    }
  }

  void _drop() {
    _generation++;
    _prepare?.cancel();
    _prepare = null;
    _key = null;
    _crop?.dispose();
    _crop = null;
  }

  @override
  void didHaveMemoryPressure() {
    // Flutter also sends this for Android TRIM_MEMORY_UI_HIDDEN, which
    // can precede SCREEN_OFF. Keep only the flattened crop across a pause.
    if (_crop != null && (_paused || !m.visible || _armed)) return;
    _drop();
    _clear();
    _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events.cancel();
    _cancel();
    _drop();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_armed || _crop == null || m.page != PageId.home) {
      return m.localRiver ? River(m) : const SizedBox.shrink();
    }
    return IgnorePointer(
      child: FadeTransition(
        opacity: _fade,
        child: ColoredBox(
          color: paper,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (m.desktopPaper)
                PaperEffects(
                  settings: m.effects,
                  dark: paper.computeLuminance() < .3,
                ),
              FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: 400,
                  height: pageHeight,
                  child: Stack(
                    children: [
                      Positioned.fromRect(
                        rect: Framing(m).main,
                        child: RawImage(
                          image: _crop,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.low,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RiverState extends State<_Scene> with WidgetsBindingObserver {
  final lighting = _Lighting();
  Map<int, ui.Image> images = {};
  Timer? _focusExpiry;
  late bool _lastNear;
  @override
  void initState() {
    super.initState();
    _lastNear = widget.motion.near;
    WidgetsBinding.instance.addObserver(this);
    load(widget.botan);
  }

  @override
  void didHaveMemoryPressure() {
    _focusExpiry?.cancel();
    _focusExpiry = null;
    lighting.dispose();
  }

  @override
  void didUpdateWidget(_Scene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.motion.near) {
      _focusExpiry?.cancel();
      _focusExpiry = null;
    } else if (_lastNear) {
      _focusExpiry = Timer(const Duration(seconds: 3), () {
        _focusExpiry = null;
        if (mounted && !widget.motion.near) lighting.clearFocus();
      });
    }
    _lastNear = widget.motion.near;
    if (!widget.motion.shadows) lighting._clearShadows();
  }

  int _loadId = 0;

  @override
  void reassemble() {
    super.reassemble();
    load(widget.botan);
  }

  Future<void> load(bool next) async {
    final request = ++_loadId;
    final fresh = <int, ui.Image>{};
    final ids = widget.detail
        ? (next ? [0, 1, 2, 5] : [0, 3])
        : [0, 1, 2, 3, 4, 5];
    try {
      for (final i in ids) {
        if (!mounted || request != _loadId) return;
        final path = 'assets/folio/${next ? "botan" : "ibuki"}-$i.webp';
        if (!widget.detail) {
          try {
            final compressed = await loadAstcImage(
              path.replaceFirst('.webp', '.astc'),
            );
            if (compressed != null) {
              fresh[i] = compressed;
              if (i == 0) debugPrint('FOLIO ASTC loaded $path');
              continue;
            }
            if (i == 0) debugPrint('FOLIO ASTC unavailable, using WebP');
          } catch (error) {
            debugPrint('FOLIO ASTC fallback $path $error');
          }
        }
        fresh[i] = await _plane(next, i, widget.detail ? 960 : null);
      }
      if (!mounted || request != _loadId) return;
      lighting.dispose();
      for (final image in images.values) {
        image.dispose();
      }
      setState(() => images = fresh);
      if (!widget.detail &&
          widget.motion.wallpaper &&
          widget.botan == widget.motion.botan) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.motion.markPainted();
        });
      }
    } finally {
      if (!identical(images, fresh)) {
        for (final im in fresh.values) {
          im.dispose();
        }
      }
    }
  }

  @override
  void dispose() {
    _focusExpiry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    lighting.dispose();
    for (final im in images.values) {
      im.dispose();
    }
    super.dispose();
  }

  // The visible scene fills its own cache during paint. Only prepare the
  // other scene at rest, using the exact same sources and scale as paint.
  bool get _warmStandby {
    final m = widget.motion;
    return m.near &&
        m.swipeCharacter &&
        widget.botan != m.botan &&
        m.page == PageId.home &&
        images.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final painter = _PaintRiver(
      widget.motion,
      widget.detail,
      images,
      lighting,
      widget.botan,
      View.of(context).devicePixelRatio,
    );
    if (_warmStandby) {
      final generation = lighting.generation;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_warmStandby ||
            generation != lighting.generation ||
            painter.images != images) {
          return;
        }
        final size = context.size;
        if (size != null && !size.isEmpty) painter.warmFocus(size);
      });
    }
    final art = RepaintBoundary(
      child: CustomPaint(painter: painter, size: Size.infinite),
    );
    if (widget.detail) {
      final rect = Framing(widget.motion).detailScene(widget.botan);
      final side = _detailSide(widget.botan, 0);
      final scale = rect.width / side;
      return OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: side,
        maxWidth: side,
        minHeight: side,
        maxHeight: side,
        child: Transform(
          transform: Matrix4.identity()
            ..translateByDouble(rect.left, rect.top, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1),
          child: art,
        ),
      );
    }
    // Fade the illustration into the actual background, including its folds.
    return Opacity(opacity: 1 - Framing(widget.motion).fade, child: art);
  }
}

double _detailSide(bool botan, double w) =>
    botan ? 420 + 80 * w : 437 + 155 * w;

class _PaintRiver extends CustomPainter {
  _PaintRiver(
    this.m,
    this.detail,
    this.images,
    this.lighting,
    this.botan,
    this.pixelRatio,
  ) : _stable =
          m.page == PageId.home ||
              m.changingCharacter ||
              (detail && Framing(m).narrow == 0)
          ? (m.near, m.shadows, m.sun, m.canopy, m.amount, lighting.generation)
          : null,
      super(repaint: m.tilt);

  // Today changes the transform outside the boundary. A wide Index changes
  // parallax, and sensor updates repaint independently through m.tilt.
  final (bool, bool, double, double, double, int)? _stable;
  final Motion m;
  final bool detail;
  final Map<int, ui.Image> images;
  final _Lighting lighting;
  final bool botan;
  final double pixelRatio;
  @override
  bool shouldRepaint(_PaintRiver old) =>
      _stable == null ||
      _stable != old._stable ||
      m != old.m ||
      detail != old.detail ||
      botan != old.botan ||
      images != old.images ||
      lighting != old.lighting ||
      pixelRatio != old.pixelRatio;

  // For the detail strip only, keep a fixed blur in image space across
  // Today. Use the midpoint of the two framing sizes as the reference.
  // The sharp layers still sample their original 960 px images.
  int _pixels(Size size, double side) => detail
      ? 640
      : (side * size.width * pixelRatio / 400).ceil().clamp(1, 1280);

  double _blur(int i) => i >= 3
      ? 0.0
      : (botan ? const [2.4, 2.1, 1.8][i] : const [2.4, 1.8, 1.65][i]);

  void warmFocus(Size size) {
    final side = detail
        ? _detailSide(botan, .5)
        : Framing(m).scene(botan).width;
    final pixels = _pixels(size, side);
    for (final i in images.keys) {
      if (_blur(i) > 0) _focused(i, pixels, side);
    }
    // Standby only needs the finished layers for its next slide.
    lighting._clearShadows();
  }

  (double, double)? _light(int i) =>
      !botan && !detail && m.shadows && (i == 1 || i == 2)
      ? (m.sun, m.canopy)
      : null;

  ui.Image _focused(int i, int pixels, double side) => lighting.focus(
    i,
    images[i]!,
    _light(i),
    _source,
    pixels,
    detail ? _detailSide(botan, .5) : side,
    // Tuned against the live detail filter on the phone. At 640 px
    // the offscreen pass otherwise leaves distant foliage too sharp.
    detail ? _blur(i) * 1.75 : _blur(i),
  );

  ui.Image _source(int i) {
    final light = _light(i);
    if (light == null) return images[i]!;
    // Ibuki's receiving planes must include the shadows before defocus.
    return lighting.obtain(i, light, () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final side = images[i]!.width.toDouble();
      final tile = Rect.fromLTWH(0, 0, side, side);
      final ox = side * .75, oy = side * .708;
      void stamp(int source, Rect area, Paint brush) {
        final image = images[source]!;
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          area,
          brush,
        );
      }

      canvas.save();
      stamp(i, tile, Paint());
      // Both light masks come from the eyecatch. Keep the figure's
      // mask in its local frame and move the pavement shadow farther.
      final u = side / 1024;
      final offset = (m.sun - .22) * u;
      void shade(
        int source,
        Offset delta,
        Color tint,
        double opacity, {
        double blur = 0,
      }) {
        final brush = Paint()
          ..blendMode = BlendMode.srcATop
          ..colorFilter = ColorFilter.mode(
            tint.withValues(alpha: opacity),
            BlendMode.srcIn,
          );
        if (blur > 0)
          brush.imageFilter = ui.ImageFilter.blur(
            sigmaX: blur * u,
            sigmaY: blur * u,
          );
        stamp(source, tile.shift(delta), brush);
      }

      if (i == 1) {
        shade(
          4,
          Offset(offset * 62, 0),
          const Color(0xff3158a1),
          .47 + .46 * m.canopy,
        );
        shade(
          4,
          Offset(offset * 62 + 15 * u, -29 * u),
          const Color(0xff3666b7),
          .48 * m.canopy,
        );
        canvas.save();
        canvas.translate(ox, oy);
        canvas.transform(
          (Matrix4.identity()
                ..setEntry(0, 0, .92)
                ..setEntry(0, 1, -.26 - m.sun * .34)
                ..setEntry(1, 1, .54))
              .storage,
        );
        canvas.translate(-ox, -oy);
        shade(2, Offset.zero, const Color(0xff264988), .56, blur: 2.2);
        canvas.restore();
      } else {
        // Warm sun on the parka through the holes in the character matte.
        canvas.saveLayer(tile, Paint()..blendMode = BlendMode.srcATop);
        canvas.drawRect(
          Rect.fromLTWH(693 * u, 390 * u, 160 * u, 145 * u),
          Paint()..color = const Color(0xbff9ee97),
        );
        stamp(
          5,
          tile.shift(Offset(offset * 3, 3 * u)),
          Paint()..blendMode = BlendMode.dstOut,
        );
        canvas.restore();
        shade(
          5,
          Offset(offset * 3, 3 * u),
          const Color(0xff232639),
          .22 + .31 * m.canopy,
        );
      }
      canvas.restore();
      final picture = recorder.endRecording();
      final result = picture.toImageSync(side.toInt(), side.toInt());
      picture.dispose();
      return result;
    });
  }

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  void draw(Canvas canvas, Size size, {bool neutral = false}) {
    final f = Framing(m);
    if (size.isEmpty) return;

    if (!detail && (f.fade == 1 || f.aperture.isEmpty)) return;
    canvas.save();
    if (!detail) {
      canvas.scale(size.width / 400, size.height / pageHeight);
      canvas.clipRect(f.aperture);
    }
    if (images.isEmpty) {
      canvas.drawColor(riverTeal, BlendMode.src);
      canvas.restore();
      return;
    }
    final scene = detail ? Offset.zero & size : f.scene(botan);
    final side = scene.width;
    final dx = neutral
            ? 0.0
            : m.x * m.amount * f.horizontalMotion * (botan ? .54 : 1),
        dy = neutral ? 0.0 : m.y * m.amount * f.verticalMotion;
    final layers = botan
        ? (detail ? [0, 1, 2, 5] : [0, 1, 2, 3, 4, 5])
        : (detail ? [0, 3] : [0, 1, 2, 3]);
    final tile = Rect.fromLTWH(0, 0, side, side);
    // Three main planes per character (up to 18.75 MiB each scene).
    // Both detail strips together use four 640 px planes (6.25 MiB).
    final reuseFocus =
        m.near &&
        (botan == m.botan || m.swipeCharacter || m.changingCharacter) &&
        (detail || (f.d == 0 && f.c == 0));
    final pixels = _pixels(size, side);

    for (final i in layers) {
      final surface = botan ? i == 3 || i == 4 : i == 1 || i == 2;
      final fx = botan ? .51 : .75, fy = botan ? .82 : .708;
      final z = botan
          ? const [1.0, .81, .65, .47, .47, .16][i]
          : const [1.0, .88, .88, .23][i];
      final ox = side * (surface ? fx : .5), oy = side * (surface ? fy : .5);
      final perspective = Matrix4.identity()
        ..setEntry(3, 2, -1 / math.max(940, side * 1.8))
        ..rotateY(dx * (.9 + z * 3.6) * math.pi / 180)
        ..rotateX(-dy * (1 + z * 3) * math.pi / 180);
      if (botan ? i == 4 : i == 2)
        perspective.multiply(
          Matrix4.identity()
            ..setEntry(0, 1, .023 * dx)
            ..setEntry(1, 1, 1 + .018 * dy),
        );
      canvas.save();
      canvas.translate(
        scene.left + ox + dx * z * 25,
        scene.top + oy + dy * z * 20,
      );
      canvas.transform(perspective.storage);
      canvas.translate(-ox, -oy);
      final blur = m.near ? _blur(i) : 0.0;
      final paint = Paint()..filterQuality = FilterQuality.low;
      final image = reuseFocus && blur > 0
          ? _focused(i, pixels, side)
          : _source(i);
      if (!reuseFocus && blur > 0) {
        paint.imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur);
      }
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        tile,
        paint,
      );
      canvas.restore();
    }
    canvas.restore();
  }
}

class FolioWallpaper extends StatefulWidget {
  const FolioWallpaper({super.key});
  @override
  State<FolioWallpaper> createState() => _WallState();
}

class _WallState extends State<FolioWallpaper> with TickerProviderStateMixin {
  late final Motion motion = Motion(true, this);
  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final landscape = constraints.maxWidth > constraints.maxHeight;
      return ValueListenableBuilder<int>(
        valueListenable: motion.displayRotation,
        child: River(motion),
        builder: (context, rotation, child) {
          // Keep the portrait launcher's physical composition when Recents
          // gives the wallpaper a rotated buffer. Size and rotation can
          // change in either order, so never turn an already portrait buffer.
          final turns = landscape ? (rotation == 3 ? 1 : -1) : 0;
          return RotatedBox(quarterTurns: turns, child: child);
        },
      );
    },
  );
}
