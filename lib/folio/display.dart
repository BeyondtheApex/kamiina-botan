import 'package:launcher_sdk/launcher_sdk.dart';

/// Android's mode IDs belong to the current display. Persist Hz only, and
/// never select a different resolution just to change the refresh rate.
class FolioDisplay {
  int hz = 0;
  Map<int, int> modes = const {};

  static Map<int, int> matchingModes(Map current, List<Map> supported) {
    final rates = <int, int>{};
    for (final mode in supported) {
      if (mode['width'] != current['width'] ||
          mode['height'] != current['height'])
        continue;
      final rate = mode['refreshRate'];
      final id = mode['id'];
      if (rate is num && rate.isFinite && rate > 0 && id is int && id > 0) {
        rates.putIfAbsent(rate.round(), () => id);
      }
    }
    return rates;
  }

  Future<void> query() async {
    final current = await LauncherDisplay.activeMode();
    final choices = await LauncherDisplay.supportedModes();
    modes = matchingModes(current, choices);
  }

  Future<void> request(int rate) async {
    if (rate != 0) await query();
    final mode = modes[rate];
    if (rate != 0 && mode == null) throw StateError('Unavailable display mode');
    await LauncherDisplay.setPreferredMode(mode ?? 0);
    hz = rate;
  }
}
