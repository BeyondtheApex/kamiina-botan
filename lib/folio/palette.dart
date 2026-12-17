import 'package:launcher_sdk/launcher_sdk.dart';

/// A restart must not apply a draft or a switch made with sync disabled.
class FolioPalette {
  static const ibuki = 0xff4d9fa5;
  static const botan = 0xffed8794;
  static const key = 'wallpaperColors';
  static final topic = LayerTopic<int>(
    'folio01b.color.v1',
    LayerCodec((v) => v, (v) => v as int),
  );

  static int? _read(Object? raw) =>
      raw is int && raw >= 0xff000000 && raw <= 0xffffffff ? raw : null;

  static int lastApplied(Map prefs) {
    final data = prefs[key];
    return (data is Map ? _read(data['applied']) : null) ??
        (prefs['character'] == 'botan' ? botan : ibuki);
  }

  final colors = {false: ibuki, true: botan};
  bool sync = false;
  int applied = ibuki;

  void restore(Map prefs) {
    final data = prefs[key];
    final map = data is Map ? data : const {};
    colors[false] = _read(map['ibuki']) ?? ibuki;
    colors[true] = _read(map['botan']) ?? botan;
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
