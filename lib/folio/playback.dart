part of 'home.dart';

class _Playback extends ChangeNotifier {
  final elapsed = Stopwatch();
  Map track = const {}, battery = const {};
  final List<StreamSubscription> subscriptions = [];
  Timer? timer;
  _Playback() {
    if (!LauncherHost.available) return;
    subscriptions.add(
      LauncherHost.batteryChanges.listen((data) {
        battery = data;
        notifyListeners();
      }, onError: (Object e) => debugPrint('FOLIO battery: $e')),
    );
    subscriptions.add(
      LauncherHost.mediaChanges.listen((data) {
        track = data;
        elapsed
          ..reset()
          ..start();
        timer?.cancel();
        if (playing && data['position'] != null) {
          timer = Timer.periodic(
            const Duration(seconds: 1),
            (_) => notifyListeners(),
          );
        }
        notifyListeners();
      }, onError: (Object e) => debugPrint('FOLIO media: $e')),
    );
  }
  bool get playing => track['playing'] == true;
  int get duration => track['duration'] ?? 0;
  int get position {
    final start = track['position'] as int? ?? 0;
    final speed = track['speed'] as num? ?? 1;
    final value =
        start + (playing ? (elapsed.elapsedMilliseconds * speed).round() : 0);
    return duration > 0 ? value.clamp(0, duration) : value;
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final sub in subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }
}

extension PlaybackControls on _HomeState {
  Future<void> systemAction(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (mounted) message(lang.menu.actionUnavailable);
    }
  }

  Entry? get preferredApp =>
      allApps.where((app) => app.id == preferredPlayer).firstOrNull;

  Widget playerSetting() => setting(
    'Music player',
    lang.notes?.musicPlayerHint,
    ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 158),
      child: tap(
        choosePlayer,
        SizedBox(
          height: 42,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: txt(
                  preferredApp?.launcherLabel(context.strings) ?? 'Choose',
                  16,
                  true,
                ),
              ),
              txt('  ↗', 16, true),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> choosePlayer({bool launchAfter = false}) async {
    final choices = musicPlayers(allApps);
    final chosen = await sheet<String>(
      (c) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(lang.menu.musicPlayer, 30),
          gap(8),
          lang.hint(lang.notes?.playerSourceHint),
          gap(12),
          if (choices.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: txt(lang.menu.noMusicPlayers),
            ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: choices.length,
              itemBuilder: (_, i) {
                final app = choices[i];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: txt(app.launcherLabel(context.strings), 18),
                  trailing: app.id == preferredPlayer
                      ? const Icon(Icons.check, color: rose)
                      : null,
                  onTap: () => Navigator.pop(c, app.id),
                );
              },
            ),
          ),
          if (preferredPlayer != null)
            action(lang.menu.clearPreference, () => Navigator.pop(c, '')),
        ],
      ),
    );
    if (!mounted || chosen == null) return;
    change(() => preferredPlayer = chosen.isEmpty ? null : chosen);
    if (launchAfter && chosen.isNotEmpty && preferredApp != null) {
      await launch(preferredApp!);
    }
  }

  Future<void> openPlayer() async {
    final source = playback.track['active'] == true
        ? playback.track['sourcePackage'] as String?
        : null;
    final target = playerTarget(allApps, source, preferredPlayer);
    if (target != null) {
      await launch(target);
    } else if (source != null) {
      message(lang.menu.mediaUnavailable);
    } else {
      await choosePlayer(launchAfter: true);
    }
  }

  Widget music({bool expanded = false}) => ListenableBuilder(
    listenable: playback,
    builder: (context, _) {
      final info = playback.track;
      final allowed = info['access'] == true;
      if (!allowed || info['active'] != true) {
        return SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(
                child: tap(
                  openPlayer,
                  Row(
                    children: [
                      const Icon(
                        Icons.music_note_outlined,
                        color: rose,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: txt(
                          preferredApp?.launcherLabel(context.strings) ??
                              lang.menu.pickPlayer,
                          17,
                          true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!allowed)
                action(
                  lang.menu.enableControls,
                  () => systemAction(LauncherHost.openMediaSettings),
                ),
            ],
          ),
        );
      }
      final version = info['trackVersion'] as int?;
      return FolioMediaControls(
        key: ValueKey((version, info['title'], info['artist'], expanded)),
        onOpen: openPlayer,
        expanded: expanded,
        title: info['title'] as String? ?? '',
        artist: info['artist'] as String?,
        coverVersion: info['coverVersion'] as int?,
        loadCover: LauncherHost.mediaArtwork,
        playing: playback.playing,
        duration: playback.duration,
        position: info['position'] == null ? null : playback.position,
        seekable: info['seekable'] == true,
        control: (action, position) => systemAction(
          () => LauncherHost.controlMedia(
            action,
            position: position,
            trackVersion: version,
          ),
        ),
      );
    },
  );
  Widget batteryCard() => ListenableBuilder(
    listenable: playback,
    builder: (context, _) {
      final level = playback.battery['percent'];
      return row([
        txt(level == null ? '—' : '$level%', 43),
        txt(playback.battery['state'] ?? '', 16, true),
      ]);
    },
  );
}
