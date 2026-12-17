import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'catalog.dart';

import 'package:launcher_sdk/launcher_sdk.dart';

class AppDirectory extends StatefulWidget {
  const AppDirectory({super.key, required this.child});
  final Widget child;

  static void setDefaultSource(BuildContext context, String source) {
    final directory = context.findAncestorStateOfType<_AppDirectoryState>();
    if (directory == null || directory.defaultSource == source) return;
    directory.defaultSource = source;
    if (LauncherHost.available) directory.refresh();
  }

  static List<Entry> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DirectoryScope>()!.apps;
  static List<(String, int)> pausedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DirectoryScope>()!.paused;

  @override
  State<AppDirectory> createState() => _AppDirectoryState();
}

class _AppDirectoryState extends State<AppDirectory>
    with WidgetsBindingObserver {
  late List<Entry> apps = const [];
  List<(String, int)> paused = const [];
  StreamSubscription<void>? subscription;
  bool dirty = false;
  bool loading = false;
  bool suspended = false;

  bool layerApiAvailable = true;
  String defaultSource = 'system';
  int fallbackRevision = 0;

  // Only a validated foreground snapshot is published. Keep its entries while
  // paused so an unlocked secondary profile can reuse them after revalidation.
  Map<String, Entry> known = {};
  int? lastPixels;

  Future<List<Entry>> loadEntries(List<Map<Object?, Object?>> rows) async {
    final result = <Entry>[];
    final missing = <int, List<Entry>>{};
    if (rows.isEmpty) return result;
    // Dart picks the source per entry. Only non-system artwork needs an
    // additional revision lookup for the selected resource and its fallbacks.
    final selected = [
      for (var i = 0; i < rows.length; i++)
        if (Entry.selectSource(rows[i]['icon'] as Map?, defaultSource) !=
            'system')
          i,
    ];
    if (selected.isNotEmpty) rows = [...rows];
    for (var start = 0; start < selected.length; start += 256) {
      final indices = selected.sublist(
        start,
        math.min(start + 256, selected.length),
      );
      List<String>? revisions;
      try {
        revisions = await LauncherIconSheet.revisions([
          for (final i in indices)
            {
              'component': rows[i]['component'],
              'source': Entry.selectSource(
                rows[i]['icon'] as Map?,
                defaultSource,
              ),
            },
        ]);
      } on PlatformException catch (e) {
        if (!{'undeclared', 'unsupported', 'not_implemented'}.contains(e.code))
          rethrow;
      } on MissingPluginException {
        /* Older hosts return no source revision. */
      }
      for (var n = 0; n < indices.length; n++) {
        final i = indices[n];
        rows[i] = {
          ...rows[i],
          'iconRevision':
              "${rows[i]['iconRevision']}/${revisions?[n] ?? ++fallbackRevision}",
        };
      }
    }
    final tileBudget = rows.fold<int>(
      0,
      (n, row) => n + (_usesLayers(row['icon'] as Map?) ? 6 : 1),
    );
    final preferred = (48 * View.of(context).devicePixelRatio).ceil().clamp(
      24,
      144,
    );
    final target = math
        .sqrt(4 * 1024 * 1024 / tileBudget)
        .floor()
        .clamp(24, preferred);
    // Small catalog fluctuations do not justify replacing every decoded atlas.
    final last = lastPixels;
    final pixels =
        last != null &&
            last <= preferred &&
            (last - target).abs() <= target * .10
        ? last
        : target;
    lastPixels = pixels;
    for (final row in rows) {
      final old = known['${row['profile']}:${row['component']}'];
      final style = row['icon'] as Map?;
      final source = Entry.selectSource(style, defaultSource);
      final art = old?.artwork;
      final cacheHit =
          art != null &&
          art.atlas.sheet.pixels == pixels &&
          old!.iconRevision == row['iconRevision'] &&
          old.source == source &&
          old.iconStyle['pack'] == style?['pack'] &&
          old.iconStyle['drawable'] == style?['drawable'] &&
          _usesLayers(old.iconStyle) == _usesLayers(style) &&
          art.atlas.sheet.icons[art.index].containsKey('original');
      final needsLoad =
          layerApiAvailable && row['iconRevision'] != null && !cacheHit;
      if (!needsLoad &&
          old != null &&
          old.source == source &&
          old.matchesAndroid(row)) {
        result.add(old);
        continue;
      }
      final app = Entry.fromAndroid(row)..source = source;
      if (cacheHit) app.artwork = art;
      result.add(app);
      if (needsLoad) (missing[app.profile] ??= []).add(app);
    }
    for (final group in missing.values) {
      for (int start = 0; start < group.length; start += 12) {
        if (!mounted || suspended || dirty) return result;
        final page = group.sublist(start, math.min(start + 12, group.length));
        try {
          final sheet = await LauncherIconSheet.load([
            for (final app in page)
              {
                'component': app.component,
                'profile': app.profile,
                if (app.source != 'system' ||
                    app.iconStyle.containsKey('source'))
                  'source': app.source,
                if (app.iconStyle['pack'] != null)
                  'pack': app.iconStyle['pack'],
                if (app.iconStyle['drawable'] != null)
                  'drawable': app.iconStyle['drawable'],
                'layers': _usesLayers(app.iconStyle),
              },
          ], pixels: pixels);
          if (!mounted || suspended || dirty) {
            sheet.dispose();
            return result;
          }
          final atlas = AppIconAtlas(sheet);
          for (int i = 0; i < page.length; i++) {
            page[i].artwork = AppIconArtwork(atlas, i);
          }
        } on PlatformException catch (error) {
          if (!{
            'undeclared',
            'unsupported',
            'not_implemented',
          }.contains(error.code))
            rethrow;
          layerApiAvailable = false;
          return result;
        } on MissingPluginException {
          layerApiAvailable = false;
          return result;
        }
      }
    }
    return result;
  }

  static bool _usesLayers(Map? style) =>
      style?['tint'] != null || (style?['crop'] ?? 'original') != 'original';

  Future<List<Map<Object?, Object?>>?> visibleProfiles() async {
    try {
      return await LauncherHost.appProfiles();
    } on PlatformException catch (error) {
      // A shell can reuse this directory while only declaring apps.list/watch.
      if (error.code == 'undeclared') return null;
      rethrow;
    }
  }

  @override
  void initState() {
    super.initState();
    if (LauncherHost.available) {
      WidgetsBinding.instance.addObserver(this);
      subscription = LauncherHost.appChanges.listen((_) => refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      suspended = false;
      refresh();
    } else if (!suspended &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      suspended = true;
      dirty = true;
      // Android can lock a profile while this window has no catalog listener.
      // Render only the owning user's cached entries until a new snapshot arrives.
      setState(() {
        if (apps.any((app) => app.profileKind != 'current')) {
          apps = apps.where((app) => app.profileKind == 'current').toList();
        }
        paused = const [];
      });
    }
  }

  @override
  void didHaveMemoryPressure() {
    if (suspended) known = {for (final app in apps) app.id: app};
  }

  Future<void> refresh() async {
    dirty = true;
    if (loading || suspended) return;
    loading = true;
    try {
      while (mounted && dirty && !suspended) {
        dirty = false;
        try {
          final rows = await LauncherHost.listApps();
          if (!mounted || dirty) continue;
          final next = await loadEntries(rows);
          if (!mounted || dirty) continue;
          final profiles = await visibleProfiles();
          if (!mounted || dirty) continue;
          // A profile may have locked after listApps returned its activities.
          final accessible = profiles == null
              ? null
              : {
                  for (final profile in profiles)
                    if (profile['unlocked'] == true && profile['quiet'] != true)
                      profile['profile'] as int,
                };
          final visible = [
            for (final app in next)
              if (accessible == null || accessible.contains(app.profile)) app,
          ];
          final quiet = [
            for (final profile in profiles ?? const <Map<Object?, Object?>>[])
              if (profile['quiet'] == true && profile['kind'] != 'private')
                (
                  profile['kind'] as String? ?? 'other',
                  profile['profile'] as int,
                ),
          ];
          known = {for (final app in visible) app.id: app};
          final entriesChanged = !listEquals(apps, visible);
          final profilesChanged = !listEquals(paused, quiet);
          if (entriesChanged || profilesChanged) {
            setState(() {
              if (entriesChanged) apps = visible;
              if (profilesChanged) paused = quiet;
            });
          }
        } on PlatformException catch (error) {
          // A profile can lock between the platform's profile and activity queries.
          if (mounted && !dirty)
            setState(() {
              known = {};
              apps = const [];
              paused = const [];
            });
          FlutterError.reportError(FlutterErrorDetails(exception: error));
        }
      }
    } finally {
      loading = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _DirectoryScope(apps: apps, paused: paused, child: widget.child);
}

class _DirectoryScope extends InheritedWidget {
  const _DirectoryScope({
    required this.apps,
    required this.paused,
    required super.child,
  });
  final List<Entry> apps;
  final List<(String, int)> paused;

  @override
  bool updateShouldNotify(_DirectoryScope oldWidget) =>
      apps != oldWidget.apps || paused != oldWidget.paused;
}
