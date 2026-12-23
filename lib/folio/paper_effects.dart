import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

enum PaperTexture {
  foil('assets/folio/folds.png'),
  cotton('assets/folio/cotton.png');

  const PaperTexture(this.asset);
  final String asset;
}

typedef PaperSettings = ({
  bool visible,
  bool paper,
  bool bubbles,
  PaperTexture texture,
});

/// Phases are in screen heights. Only a bubble that crosses the top may
/// wrap to the bottom. A negative phase schedules a staggered new arrival.
class BubbleField extends ChangeNotifier {
  static const count = 19;
  final phases = Float64List(count)..fillRange(0, count, 1);
  bool _spawning = false;
  bool get active => _spawning || phases.any((p) => p >= 0 && p < 1);
  static double period(int i) => 9 + (i * 7.47) % 16;

  Duration? _hiddenDrain;
  bool _visible = false;

  // Don't render behind other apps. On return, account for time that
  // already elapsed while the last lock-screen bubbles were drifting out.
  void configure({
    required bool visible,
    required bool bubbles,
    required Duration now,
  }) {
    final since = _hiddenDrain;
    if (since != null && (visible || bubbles)) {
      _hiddenDrain = null;
      advance((now - since).inMicroseconds / 1e6);
    }
    setSpawning(bubbles, prime: !_visible || !visible);
    if (!visible && !bubbles && active) _hiddenDrain ??= now;
    _visible = visible;
  }

  void setSpawning(bool enabled, {bool prime = false}) {
    if (enabled == _spawning && !prime) return;
    _spawning = enabled;
    for (var i = 0; i < count; i++) {
      if (phases[i] >= 0 && phases[i] < 1) continue;
      if (!enabled) {
        phases[i] = 1;
      } else if (prime) {
        phases[i] = (.12 + i * .618034) % 1;
      } else {
        phases[i] = -(i * 7 % count) * .36 / period(i);
      }
    }
    notifyListeners();
  }

  void advance(double seconds) {
    for (var i = 0; i < count; i++) {
      if (phases[i] >= 1) continue;
      final p = phases[i] + seconds / period(i);
      phases[i] = p < 1
          ? p
          : _spawning
          ? p % 1
          : 1;
    }
    notifyListeners();
  }
}

class PaperEffects extends StatefulWidget {
  const PaperEffects({super.key, required this.settings, required this.dark});
  final ValueListenable<PaperSettings> settings;
  final bool dark;

  @override
  State<PaperEffects> createState() => _PaperEffectsState();
}

class _PaperEffectsState extends State<PaperEffects>
    with TickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );
  late final _opacity = _fade.drive(CurveTween(curve: Curves.easeInOut));
  final _field = BubbleField();
  final _clock = Stopwatch()..start();
  late final _ticker = createTicker(_tick);
  Duration? _last;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_sync);
    _sync();
  }

  @override
  void didUpdateWidget(PaperEffects oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settings != oldWidget.settings) {
      oldWidget.settings.removeListener(_sync);
      widget.settings.addListener(_sync);
      _sync();
    }
  }

  void _sync() {
    final state = widget.settings.value;
    // Set the first visible frame before the screen wakes. When already
    // visible, reverse the current fade without jumping to either endpoint.
    if (!_visible || !state.visible) {
      _fade.value = state.paper ? 1 : 0;
    } else if (state.paper != _fade.isForwardOrCompleted) {
      if (state.paper) {
        _fade.forward();
      } else {
        _fade.reverse();
      }
    }
    _field.configure(
      visible: state.visible,
      bubbles: state.bubbles,
      now: _clock.elapsed,
    );
    _visible = state.visible;
    if (_visible && _field.active) {
      if (!_ticker.isActive) _ticker.start();
    } else {
      _stop();
    }
  }

  void _tick(Duration elapsed) {
    final previous = _last;
    _last = elapsed;
    if (previous != null) {
      _field.advance((elapsed - previous).inMicroseconds / 1e6);
    }
    if (!_field.active) _stop();
  }

  void _stop() {
    _ticker.stop();
    _last = null;
  }

  @override
  void dispose() {
    widget.settings.removeListener(_sync);
    _ticker.dispose();
    _fade.dispose();
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: _opacity,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _PinkWash(widget.dark),
              // Keep the old sheet visible until the new texture has decoded.
              child: ValueListenableBuilder<PaperSettings>(
                valueListenable: widget.settings,
                builder: (_, state, _) => Image.asset(
                  state.texture.asset,
                  scale: 1,
                  gaplessPlayback: true,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.low,
                  color: widget.dark ? const Color(0x99ffffff) : null,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(painter: _Bubbles(_field, widget.dark)),
        ),
      ],
    ),
  );
}

class _PinkWash extends CustomPainter {
  const _PinkWash(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final pink = Color(dark ? 0x28ff969b : 0x40ff969b);
    for (final center in [
      const Alignment(1.04, -.42),
      const Alignment(-.86, .78),
    ]) {
      final shader = RadialGradient(
        center: center,
        radius: .53,
        colors: [
          pink,
          pink.withValues(alpha: pink.a * .76),
          pink.withValues(alpha: 0),
        ],
        stops: const [0, .37, 1],
      ).createShader(area);
      canvas.drawRect(area, Paint()..shader = shader);
      shader.dispose();
    }
  }

  @override
  bool shouldRepaint(_PinkWash old) => old.dark != dark;
}

class _Bubbles extends CustomPainter {
  _Bubbles(this.field, this.dark) : super(repaint: field);
  final BubbleField field;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 400;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .64 * scale;
    for (int i = 0; i < BubbleField.count; i++) {
      final p = field.phases[i];
      if (p < 0 || p >= 1) continue;
      final opacity = math.min(1.0, math.min(p, 1 - p) * 5);
      paint.color = (dark ? const Color(0xffffffff) : const Color(0xff302623))
          .withValues(alpha: .55 * opacity);
      final center = Offset(
        (.034 + (i * .381966) % .93) * size.width,
        (1.035 - p * 1.07) * size.height,
      );
      final pair = i >= 11 && i < 15;
      canvas.drawCircle(
        center,
        (pair
                ? 4.2
                : i < 11
                ? 1.42
                : 2.65) *
            scale,
        paint,
      );
      if (pair) {
        canvas.drawCircle(
          center + Offset(-6.3, 8.7) * scale,
          1.55 * scale,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Bubbles old) => old.field != field || old.dark != dark;
}
