import 'package:launcher_sdk/launcher_sdk.dart';

typedef ThemeChoice = ({int color, WallpaperThemeStyle style});

/// A restart must not apply a draft or a switch made with sync disabled.
class FolioPalette {
  static const ibuki = 0xffe5d8c9;
  static const botan = 0xffed8794;
  static const key = 'wallpaperColors';
  static const defaultStyle = WallpaperThemeStyle.tonalSpot;
  static WallpaperThemeStyle _style(Object? value) =>
      WallpaperThemeStyle.values
          .where((s) => s.androidName == value)
          .firstOrNull ??
      defaultStyle;

  static final topic = LayerTopic<ThemeChoice>(
    'folio01b.theme.v1',
    LayerCodec((v) => [v.color, v.style.androidName], (v) {
      final data = v as List;
      return (color: data[0] as int, style: _style(data[1]));
    }),
  );

  static int? _read(Object? raw) =>
      raw is int && raw >= 0xff000000 && raw <= 0xffffffff ? raw : null;

  static ThemeChoice lastApplied(Map prefs) {
    final data = prefs[key];
    final map = data is Map ? data : const {};
    return (
      color:
          _read(map['applied']) ??
          (prefs['character'] == 'botan' ? botan : ibuki),
      style: _style(map['appliedStyle']),
    );
  }

  final colors = {false: ibuki, true: botan};
  bool sync = false;
  WallpaperThemeStyle style = defaultStyle;
  ThemeChoice applied = (color: ibuki, style: defaultStyle);

  void restore(Map prefs) {
    final data = prefs[key];
    final map = data is Map ? data : const {};
    colors[false] = _read(map['ibuki']) ?? ibuki;
    colors[true] = _read(map['botan']) ?? botan;
    sync = map['sync'] == true;
    style = _style(map['style']);
    applied = lastApplied(prefs);
  }

  Map<String, Object> encode() => {
    'ibuki': colors[false]!,
    'botan': colors[true]!,
    'sync': sync,
    'style': style.androidName,
    'applied': applied.color,
    'appliedStyle': applied.style.androidName,
  };
}
