import 'desktop_strings.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:launcher_sdk/launcher_sdk.dart';

class Entry {
  Entry(
    this.name,
    this.keywords,
    this.glyph,
    this.tint, {
    this.component,
    this.profile = 0,
    this.profileKind = 'current',
    this.group,
    this.systemLabel,
    this.canRequestUninstall = false,
    this.audioApp = false,
    this.displayName,
    this.iconStyle = const {},
    this.iconRevision,
    this.aliases = const [],
  });
  factory Entry.fromAndroid(Map<Object?, Object?> row) {
    final name = row['label'] as String;
    final component = row['component'] as String;
    return Entry(
      name,
      component,
      Icons.apps,
      const Color(0xffacd9c1),
      component: component,
      profile: row['profile'] as int,
      profileKind: row['profileKind'] as String? ?? 'current',
      group: row['group'] as String,
      systemLabel: row['systemLabel'] as String?,
      audioApp: row['audioApp'] == true,
      canRequestUninstall: row['canRequestUninstall'] == true,
      displayName: row['displayName'] as String?,
      iconRevision: row['iconRevision'] as String?,
      iconStyle: (row['icon'] as Map?)?.cast<String, Object?>() ?? const {},
      aliases:
          (row['aliases'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
    );
  }
  final String? component, group;
  final String? systemLabel, displayName;
  final bool canRequestUninstall, audioApp;
  // The caller has already matched the Android user and component.
  bool matchesAndroid(Map<Object?, Object?> row) =>
      iconRevision != null &&
      iconRevision == row['iconRevision'] &&
      name == row['label'] &&
      profileKind == (row['profileKind'] ?? 'current') &&
      group == row['group'] &&
      systemLabel == row['systemLabel'] &&
      audioApp == (row['audioApp'] == true) &&
      canRequestUninstall == (row['canRequestUninstall'] == true) &&
      displayName == row['displayName'] &&
      listEquals<Object?>(aliases, row['aliases'] as List? ?? const []) &&
      mapEquals<Object?, Object?>(iconStyle, row['icon'] as Map? ?? const {});
  final Map<String, Object?> iconStyle;
  String source = 'system';
  static String selectSource(Map? style, String desktopDefault) =>
      style?['source'] as String? ??
      ((style?['pack'] as String?)?.isNotEmpty == true
          ? "apk:${style!['pack']}"
          : desktopDefault);
  Map<String, Object?> get requestedIcon => {...iconStyle, 'source': source};
  final String? iconRevision;
  AppIconArtwork? artwork;
  final List<String> aliases;
  late final List<String> searchTerms = {
    for (final text in [name, ?systemLabel, ...aliases, keywords]) ...[
      text.toLowerCase(),
      ...text.toLowerCase().split(RegExp(r'\s+')),
    ],
  }.toList(growable: false);
  final int profile;
  final String profileKind;
  static String profileLabel(String kind, int serial, DesktopStrings strings) =>
      switch (kind) {
        'work' => strings.workProfile,
        'private' => strings.privateSpace,
        'clone' => strings.clone,
        _ => strings.profile('$serial'),
      };
  String qualify(String label, DesktopStrings strings) =>
      profileKind == 'current'
      ? label
      : '$label · ${profileLabel(profileKind, profile, strings)}';
  String launcherLabel(DesktopStrings strings) => qualify(name, strings);
  String get id => component == null ? name : '$profile:$component';
  final String name, keywords;
  final IconData glyph;
  final Color tint;
  String get initial => group ?? keywords[0].toUpperCase();
}

List<Entry> lookup(List<Entry> apps, String text) {
  final q = text.trim().toLowerCase();
  if (q.isEmpty) return apps;
  final exact = <Entry>[], prefix = <Entry>[], contains = <Entry>[];
  for (final app in apps) {
    var rank = 3;
    for (final term in app.searchTerms) {
      if (term == q) {
        rank = 0;
        break;
      }
      if (rank > 1 && term.startsWith(q)) rank = 1;
      if (rank > 2 && term.contains(q)) rank = 2;
    }
    switch (rank) {
      case 0:
        exact.add(app);
      case 1:
        prefix.add(app);
      case 2:
        contains.add(app);
    }
  }
  return [...exact, ...prefix, ...contains];
}

// The decoded atlas is shared by the entries of one Android profile. A dialog
// can retain an older entry past a directory refresh, so retire the native image
// only once its last artwork reference is gone.
class AppIconAtlas {
  AppIconAtlas(this.sheet) {
    _retire.attach(this, sheet);
  }
  static final _retire = Finalizer<LauncherIconSheet>(
    (sheet) => sheet.dispose(),
  );
  final LauncherIconSheet sheet;
}

class AppIconArtwork {
  const AppIconArtwork(this.atlas, this.index);
  final AppIconAtlas atlas;
  final int index;
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.art, this.style);
  final AppIconArtwork art;
  final Map<String, Object?> style;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = art.atlas.sheet, parts = sheet.icons[art.index];
    final dest = Offset.zero & size;
    final paint = Paint()..filterQuality = FilterQuality.low;
    void draw(
      String name, {
      ColorFilter? filter,
      BlendMode blend = BlendMode.srcOver,
    }) {
      final tile = parts[name];
      if (tile == null) return;
      paint.colorFilter = filter;
      paint.blendMode = blend;
      canvas.drawImageRect(sheet.image, sheet.sourceRect(tile), dest, paint);
    }

    final crop = style['crop'] ?? 'original';
    final tint = style['tint'] as int?;
    if (crop == 'original' && tint == null) {
      draw('original');
      draw('badge');
      return;
    }
    canvas.save();
    if (crop == 'circle') {
      canvas.clipPath(Path()..addOval(dest));
    } else if (crop == 'rounded') {
      canvas.clipRRect(
        RRect.fromRectAndRadius(dest, Radius.circular(size.shortestSide * .22)),
      );
    }
    final mask = crop == 'original' && parts.containsKey('mask');
    if (mask) canvas.saveLayer(dest, Paint());
    if (tint != null) {
      final filter = ColorFilter.mode(Color(tint), BlendMode.srcIn);
      draw(
        parts.containsKey('monochrome')
            ? 'monochrome'
            : parts.containsKey('foreground')
            ? 'foreground'
            : 'original',
        filter: filter,
      );
    } else if (parts.containsKey('background') ||
        parts.containsKey('foreground')) {
      draw('background');
      draw('foreground');
    } else {
      draw('original');
    }
    if (mask) {
      draw('mask', blend: BlendMode.dstIn);
      canvas.restore();
    }
    canvas.restore();
    draw('badge');
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.art != art || !mapEquals(old.style, style);
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.app, {super.key, this.size = 42});
  final Entry app;
  final double size;
  @override
  Widget build(BuildContext context) {
    final art = app.artwork;
    if (art != null) {
      if (!art.atlas.sheet.icons[art.index].containsKey('original'))
        return fallback();
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _IconPainter(art, app.iconStyle)),
      );
    }
    final component = app.component;
    if (component == null) return fallback();
    return SizedBox.square(
      dimension: size,
      child: FutureBuilder<Uint8List?>(
        key: ObjectKey(app),
        future: _icons[app] ??= app.iconStyle.isEmpty && app.source == 'system'
            ? LauncherHost.icon(component, app.profile)
            : LauncherHost.resolveIcon(
                component,
                app.profile,
                app.requestedIcon,
              ),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          return bytes == null
              ? fallback()
              : Image.memory(bytes, excludeFromSemantics: true);
        },
      ),
    );
  }

  static final _icons = Expando<Future<Uint8List?>>('launcher icons');
  Widget fallback() => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: app.tint,
      borderRadius: BorderRadius.circular(size * .29),
    ),
    child: Icon(app.glyph, color: const Color(0xff23342e), size: size * .57),
  );
}
