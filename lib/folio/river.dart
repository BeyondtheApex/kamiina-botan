import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

const riverTeal = Color(0xff548489);
const sakura = Color(0xffcc8599);
const riverBank = Color(0xffe8dfd2);
const pageHeight = 2600 / 3;
const paper = Color(0xfffffefa);
const ink = Color(0xff153c4c);
const rose = Color(0xffaa5565);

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
  Rect get detail => Rect.fromLTWH(
    0,
    743.667 * (1 - w),
    148.1 + 251.9 * w,
    123 + 288 * w - 255 * extra,
  );
  double get edition => pageHeight * (1 - c) + 186.4 * c;
  Rect get drawerPanel => switching
      ? sharedPanel
      : Rect.fromLTWH((d - 1) * drawerWidth, 0, drawerWidth, pageHeight);
  Rect get searchPanel =>
      Rect.fromLTWH((s - 1) * searchWidth, 0, searchWidth, pageHeight);
  // System wallpaper sampling sees only the ink left exposed by the panels.
  Rect get aperture => main.intersect(
    Rect.fromLTRB(
      math.max(drawerPanel.right, searchPanel.right),
      0,
      400,
      math.min(shelf, edition),
    ),
  );
  double get fade => switching ? 0 : ((s + w) * 1.65).clamp(0, 1);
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
    return detail ? slide : ColoredBox(color: paper, child: slide);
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
  (double, double)? _light;
  ui.Image obtain(
    int index,
    (double, double) light,
    ui.Image Function() render,
  ) {
    if (_light != light) {
      dispose();
      _light = light;
    }
    return _cache.putIfAbsent(index, render);
  }

  void dispose() {
    for (final im in _cache.values) {
      im.dispose();
    }
    _cache.clear();
  }
}

class _RiverState extends State<_Scene> {
  final lighting = _Lighting();
  Map<int, ui.Image> images = {};
  @override
  void initState() {
    super.initState();
    load(widget.botan);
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
        final bytes = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          targetWidth: widget.detail ? 960 : null,
        );
        try {
          fresh[i] = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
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
    lighting.dispose();
    for (final im in images.values) {
      im.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PaintRiver(
        widget.motion,
        widget.detail,
        images,
        lighting,
        widget.botan,
      ),
      size: Size.infinite,
    ),
  );
}

class _PaintRiver extends CustomPainter {
  _PaintRiver(this.m, this.detail, this.images, this.lighting, this.botan)
    : super(repaint: Listenable.merge([m, m.tilt]));
  final Motion m;
  final bool detail;
  final Map<int, ui.Image> images;
  final _Lighting lighting;
  final bool botan;
  @override
  bool shouldRepaint(_PaintRiver old) => true;
  @override
  void paint(Canvas canvas, Size size) {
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
    final scene = detail
        ? botan
              ? Rect.fromLTWH(
                  -243 + 196 * f.w,
                  -81 + 61 * f.w,
                  420 + 80 * f.w,
                  420 + 80 * f.w,
                )
              : Rect.fromLTWH(
                  -47 - 11 * f.w,
                  -171 + 94 * f.w - 70 * f.extra,
                  437 + 155 * f.w,
                  437 + 155 * f.w,
                )
        : f.scene(botan);
    final side = scene.width;
    final dx = m.x * m.amount * f.horizontalMotion * (botan ? .54 : 1),
        dy = m.y * m.amount * f.verticalMotion;
    final layers = botan
        ? (detail ? [0, 1, 2, 5] : [0, 1, 2, 3, 4, 5])
        : (detail ? [0, 3] : [0, 1, 2, 3]);
    final tile = Rect.fromLTWH(0, 0, side, side);
    void stamp(int i, Rect rect, Paint paint) {
      final im = images[i]!;
      canvas.drawImageRect(
        im,
        Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
        rect,
        paint,
      );
    }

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
      // Botan's mossy rock and character share the focus plane (3 and 4).
      final blur = m.near
          ? (botan
                ? const [2.4, 2.1, 1.8, 0.0, 0.0, 0.0][i]
                : const [2.4, 1.8, 1.65, 0.0][i])
          : 0.0;
      final paint = Paint()..filterQuality = FilterQuality.low;
      if (blur > 0)
        paint.imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur);
      if (!botan && !detail && m.shadows && (i == 1 || i == 2)) {
        // Shadows live in the receiving plane's coordinates. Reuse them
        // during head motion and zoom, invalidate when the light moves.
        final lit = lighting.obtain(i, (m.sun, m.canopy), () {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final side = images[i]!.width.toDouble();
          final tile = Rect.fromLTWH(0, 0, side, side);
          final ox = side * fx, oy = side * fy;
          void stamp(int source, Rect area, Paint brush) {
            final image = images[source]!;
            canvas.drawImageRect(
              image,
              Rect.fromLTWH(
                0,
                0,
                image.width.toDouble(),
                image.height.toDouble(),
              ),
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
        canvas.drawImageRect(
          lit,
          Rect.fromLTWH(0, 0, lit.width.toDouble(), lit.height.toDouble()),
          tile,
          paint,
        );
      } else {
        stamp(i, tile, paint);
      }
      canvas.restore();
    }
    if (!detail && f.fade > 0) {
      canvas.drawColor(paper.withValues(alpha: f.fade), BlendMode.srcOver);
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
