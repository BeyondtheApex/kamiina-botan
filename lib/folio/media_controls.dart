import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../catalog.dart' show Entry;
import '../desktop_strings.dart';
import 'river.dart';

String? _package(Entry app) => app.component?.split('/').first;

// Some players omit Android's APP_MUSIC category, including Apple Music.
List<Entry> musicPlayers(List<Entry> installed) {
  const packages = {
    'com.apple.android.music',
    'com.spotify.music',
    'com.sec.android.app.music',
    'com.google.android.apps.youtube.music',
    'com.tencent.qqmusic',
    'com.netease.cloudmusic',
    'com.kugou.android',
    'cn.kuwo.player',
    'com.luna.music',
    'com.miui.player',
    'com.android.mediacenter',
  };
  final seen = <(int, String)>{};
  return [
    for (final app in installed)
      if (_package(app) case final package?)
        if (((app.audioApp && package != 'com.shazam.android') ||
                packages.contains(package) ||
                RegExp(
                  r'音乐|音樂|\bmusic\b',
                  caseSensitive: false,
                ).hasMatch(app.systemLabel ?? app.name)) &&
            seen.add((app.profile, package)))
          app,
  ];
}

// Android's controller list belongs to the current user. Never substitute
// an identically named app from a different profile for a live session.
Entry? playerTarget(List<Entry> installed, String? source, String? preferred) =>
    installed
        .where(
          (app) => source == null
              ? app.id == preferred
              : app.profileKind == 'current' && _package(app) == source,
        )
        .firstOrNull;

class FolioMediaControls extends StatefulWidget {
  const FolioMediaControls({
    super.key,
    required this.onOpen,
    required this.title,
    required this.artist,
    required this.expanded,
    required this.playing,
    required this.duration,
    required this.position,
    required this.seekable,
    required this.control,
    required this.loadCover,
    required this.coverVersion,
  });

  final VoidCallback onOpen;
  final String title;
  final String? artist;
  final bool expanded, playing, seekable;
  final int duration;
  final int? position, coverVersion;
  final Future<Uint8List?> Function(int) loadCover;
  final Future<void> Function(String, int?) control;

  @override
  State<FolioMediaControls> createState() => _MediaControlsState();
}

class _MediaControlsState extends State<FolioMediaControls> {
  int? preview, pending;
  Timer? timeout;
  double swipe = 0;
  Future<Uint8List?>? cover;

  @override
  void initState() {
    super.initState();
    loadCover();
  }

  void loadCover() {
    final version = widget.coverVersion;
    cover = widget.expanded && version != null
        ? widget.loadCover(version)
        : null;
  }

  @override
  void didUpdateWidget(FolioMediaControls old) {
    super.didUpdateWidget(old);
    if (old.coverVersion != widget.coverVersion ||
        old.expanded != widget.expanded)
      loadCover();
    if (old.duration != widget.duration ||
        !widget.seekable ||
        widget.position == null) {
      preview = null;
      clearPending();
    } else if (pending != null && (widget.position! - pending!).abs() < 1500) {
      clearPending();
    }
  }

  void clearPending() {
    timeout?.cancel();
    pending = null;
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  void commit(int value) {
    setState(() {
      preview = null;
      clearPending();
      pending = value;
      timeout = Timer(
        const Duration(milliseconds: 1500),
        () => setState(clearPending),
      );
    });
    unawaited(widget.control('seek', value));
  }

  Widget progress(int value) => LayoutBuilder(
    builder: (_, box) {
      final enabled = widget.seekable;
      int at(double x) =>
          ((x / box.maxWidth).clamp(0.0, 1.0) * widget.duration).round();
      void update(double x) => setState(() => preview = at(x));
      final fraction = (value / widget.duration).clamp(0.0, 1.0);
      return GestureDetector(
        key: const ValueKey('folio-seek'),
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onTapUp: enabled ? (d) => commit(at(d.localPosition.dx)) : null,
        onHorizontalDragStart: enabled
            ? (d) => update(d.localPosition.dx)
            : null,
        onHorizontalDragUpdate: enabled
            ? (d) => update(d.localPosition.dx)
            : null,
        onHorizontalDragCancel: enabled
            ? () => setState(() => preview = null)
            : null,
        onHorizontalDragEnd: enabled
            ? (_) {
                if (preview != null) commit(preview!);
              }
            : null,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          // A canceled pointer can still end an accepted drag in Flutter.
          onPointerCancel: (_) {
            if (preview != null) setState(() => preview = null);
          },
          child: SizedBox(
            height: widget.expanded ? 32 : 24,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(height: 2, color: const Color(0xffcbd5d2)),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(height: 2, color: rose),
                ),
                if (enabled)
                  Align(
                    alignment: Alignment(fraction * 2 - 1, 0),
                    child: Container(
                      width: preview == null ? 7 : 12,
                      height: preview == null ? 7 : 12,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: rose,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget artwork() {
    const fallback = ColoredBox(
      color: riverBank,
      child: Center(child: Icon(Icons.album_outlined, color: rose, size: 36)),
    );
    return SizedBox.square(
      dimension: 84,
      child: FutureBuilder<Uint8List?>(
        key: ValueKey(widget.coverVersion),
        future: cover,
        builder: (_, snapshot) {
          final bytes = snapshot.data;
          return bytes == null
              ? fallback
              : Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => fallback,
                );
        },
      ),
    );
  }

  Widget label(String value, double size, {bool accent = false}) => Text(
    value,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: accent ? rose : ink,
      fontFamily: 'serif',
      height: 1.12,
      fontSize: size,
      fontStyle: accent ? FontStyle.normal : FontStyle.italic,
    ),
  );

  Widget trackName() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: (_) => swipe = 0,
    onHorizontalDragUpdate: (d) => swipe += d.delta.dx,
    onHorizontalDragEnd: (d) {
      final speed = d.primaryVelocity ?? 0;
      if (swipe.abs() < 30 && speed.abs() < 420) return;
      final direction = swipe.abs() >= 30 ? swipe : speed;
      unawaited(widget.control(direction < 0 ? 'next' : 'previous', null));
    },
    child: Listener(
      onPointerCancel: (_) => swipe = 0,
      child: SizedBox(
        width: double.infinity,
        height: widget.expanded ? 50 : 26,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            label(
              widget.title.isEmpty
                  ? context.strings.unknownTitle
                  : widget.title,
              widget.expanded ? 20 : 17,
            ),
            if (widget.expanded && widget.artist?.isNotEmpty == true)
              label(widget.artist!, 13, accent: true),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.onOpen,
    child: controls(),
  );

  Widget controls() {
    final ms = preview ?? pending ?? widget.position ?? 0;
    final seconds = ms ~/ 1000;
    final time = SizedBox(
      width: 48,
      child: Center(
        child: label(
          '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")}',
          13,
        ),
      ),
    );
    final play = IconButton(
      tooltip: widget.playing ? context.strings.pause : context.strings.play,
      color: ink,
      icon: Icon(widget.playing ? Icons.pause : Icons.play_arrow_outlined),
      onPressed: () => widget.control('toggle', null),
    );
    final hasProgress = widget.position != null && widget.duration > 0;
    if (!widget.expanded)
      return Row(
        children: [
          play,
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [trackName(), if (hasProgress) progress(ms)],
            ),
          ),
          if (widget.position != null) time,
        ],
      );
    return Row(
      children: [
        artwork(),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: trackName()),
                  play,
                ],
              ),
              if (hasProgress)
                Row(
                  children: [
                    Expanded(child: progress(ms)),
                    time,
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
