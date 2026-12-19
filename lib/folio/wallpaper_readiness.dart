/// Artwork survives a surface replacement. The right to expose it does not.
class WallpaperReadiness {
  bool _artworkPainted = false;
  bool _surfaceReady = false;
  bool _lastSent = false;

  void artworkPainted() => _artworkPainted = true;

  void surface(Map state) {
    // Preview windows and older hosts only report visibility.
    _surfaceReady =
        state['visible'] == true &&
        (!state.containsKey('frameReady') || state['frameReady'] == true);
  }

  // Resume can arrive before the wallpaper service reports its new surface.
  void pause() => _surfaceReady = false;

  bool? update({required bool visible, bool reconnect = false}) {
    final ready = visible && _surfaceReady && _artworkPainted;
    if (!reconnect && ready == _lastSent) return null;
    return _lastSent = ready;
  }
}
