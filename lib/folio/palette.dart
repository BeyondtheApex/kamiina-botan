import 'package:launcher_sdk/launcher_sdk.dart';

/// Keep edits separate from the last palette submitted to Android. A restarted
/// wallpaper must not apply drafts or a switch made with sync disabled.
class FolioPalette {
  static const ibuki = [0xff4d9fa5, 0xff829bd1, 0xffe5d8c9];
  static const botan = [0xffed8794, 0xff79bafa, 0xffb6d56c];
  static const key = 'wallpaperColors';
  static final topic = LayerTopic<List<int>>(
    'folio01b.palette.v1',
    LayerCodec((v) => v, (v) => List<int>.from(v as List)),
  );

  static List<int>? _read(Object? raw) =>
      raw is List &&
          raw.length == 3 &&
          raw.every((v) => v is int && v >= 0xff000000 && v <= 0xffffffff)
      ? List<int>.of(raw.cast<int>())
      : null;

  static List<int> lastApplied(Map prefs) {
    final data = prefs[key];
    return (data is Map ? _read(data['applied']) : null) ??
        (prefs['character'] == 'botan' ? botan : ibuki);
  }

  final colors = {
    false: [...ibuki],
    true: [...botan],
  };
  bool sync = false;
  List<int> applied = ibuki;

  void restore(Map prefs) {
    final data = prefs[key];
    final map = data is Map ? data : const {};
    colors[false] = _read(map['ibuki']) ?? [...ibuki];
    colors[true] = _read(map['botan']) ?? [...botan];
    sync = map['sync'] == true;
    applied = lastApplied(prefs);
  }

  Map<String, Object> encode() => {
    'ibuki': colors[false]!,
    'botan': colors[true]!,
    'sync': sync,
    'applied': applied,
  };
}
