import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:search_home/folio/paper_effects.dart';

void check(bool valid, String message) {
  if (!valid) throw StateError(message);
}

void verifyBubbles() {
  final field = BubbleField()..setSpawning(true, prime: true);
  final before = field.phases.toList();
  field.setSpawning(false);
  check(listEquals(before, field.phases), 'Disabling moved bubbles');
  field.advance(.5);
  for (var i = 0; i < before.length; i++) {
    final p = field.phases[i];
    check(p > before[i] && p <= 1, 'Bubble reversed or wrapped');
  }
  field.advance(26);
  check(!field.active && field.phases.every((p) => p == 1), 'Did not drain');
  field.setSpawning(true);
  field.advance(.3);
  check(field.phases.any((p) => p < 0), 'Expected staggered arrivals');
  field.setSpawning(false);
  field.advance(1);
  check(field.phases.where((p) => p < 1).length == 1, 'Spawn after disable');
  final live = field.phases.first;
  field.setSpawning(true);
  check(field.phases.first == live, 'Re-enable reset a live bubble');
  field.dispose();

  final hidden = BubbleField();
  void show(bool visible, bool bubbles, int seconds) => hidden.configure(
    visible: visible,
    bubbles: bubbles,
    now: Duration(seconds: seconds),
  );
  show(true, true, 0);
  show(true, false, 1);
  final phase = hidden.phases.first;
  show(false, false, 2);
  show(false, false, 3);
  show(true, false, 5);
  check(
    (hidden.phases.first - phase - 3 / BubbleField.period(0)).abs() < 1e-9,
    'Time behind another app was not counted exactly once',
  );
  show(false, false, 6);
  show(true, false, 35);
  check(!hidden.active, 'Old bubbles survived a long app visit');
  show(false, true, 36);
  show(true, true, 65);
  check(hidden.active, 'Lock screen failed to refill');
  hidden.dispose();

  List<double> simulate(int hz) {
    final f = BubbleField()..setSpawning(true, prime: true);
    for (var i = 0; i < hz * 7; i++) {
      f.advance(1 / hz);
    }
    f.dispose();
    return f.phases;
  }

  final a = simulate(60), b = simulate(120);
  for (var i = 0; i < a.length; i++) {
    check((a[i] - b[i]).abs() < 1e-10, 'Speed depends on refresh rate');
  }
}

Future<void> verifyFade() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final state = ValueNotifier<PaperSettings>((
    visible: true,
    texture: PaperTexture.foil,
    paper: true,
    bubbles: true,
  ));
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    exit(1);
  };
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: PaperEffects(settings: state, dark: false),
    ),
  );
  await binding.endOfFrame;
  late Animation<double> alpha;
  void inspect(Element e) {
    if (e.widget case FadeTransition fade) alpha = fade.opacity;
    e.visitChildren(inspect);
  }

  inspect(binding.rootElement!);
  check(alpha.value == 1, 'First frame did not have paper');
  state.value = (
    visible: true,
    texture: PaperTexture.cotton,
    paper: false,
    bubbles: false,
  );
  check(alpha.value == 1, 'Paper disappeared immediately');
  while (alpha.value > .8) {
    await binding.endOfFrame;
  }
  final mid = alpha.value;
  check(mid > 0, 'No intermediate fade frame');
  state.value = (
    visible: true,
    texture: PaperTexture.cotton,
    paper: true,
    bubbles: false,
  );
  check(alpha.value == mid, 'Reversing jumped');
  while (alpha.value < 1) {
    await binding.endOfFrame;
  }
  state.value = (
    visible: true,
    texture: PaperTexture.cotton,
    paper: false,
    bubbles: true,
  );
  while (alpha.value > 0) {
    await binding.endOfFrame;
  }
  state.value = (
    visible: false,
    texture: PaperTexture.cotton,
    paper: true,
    bubbles: true,
  );
  await binding.endOfFrame;
  check(
    alpha.value == 1 && binding.transientCallbackCount == 0,
    'Hidden ticker',
  );
  runApp(const SizedBox.shrink());
  await binding.endOfFrame;
  state.dispose();
}

Future<void> main() async {
  try {
    verifyBubbles();
    await verifyFade().timeout(const Duration(seconds: 8));
    print('Paper effects checks passed');
    exit(0);
  } catch (e, stack) {
    print('$e\n$stack');
    exit(1);
  }
}
