import '../lib/folio/wallpaper_readiness.dart';

// Run directly with Dart, without a Flutter engine or a device.
void main() {
  const shown = {'visible': true, 'frameReady': true};
  const pending = {'visible': true, 'frameReady': false};
  const hidden = {'visible': false, 'frameReady': true};
  const destroyed = {'visible': false, 'frameReady': false};

  void expect(bool? actual, bool? expected, String event) {
    if (actual != expected) {
      throw StateError('$event expected $expected, received $actual');
    }
  }

  final wall = WallpaperReadiness();
  bool? send({bool visible = true, bool reconnect = false}) =>
      wall.update(visible: visible, reconnect: reconnect);

  wall.surface(shown);
  expect(send(reconnect: true), false, 'first frame before artwork');
  wall.artworkPainted();
  expect(send(), true, 'artwork loaded');
  wall.pause();
  expect(send(visible: false), false, 'pause');
  expect(send(), null, 'resume before surface event');
  wall.surface(shown);
  expect(send(), true, 'same surface reused');
  expect(send(), null, 'duplicate visibility');

  wall.surface(destroyed);
  expect(send(), false, 'surface destroyed before lifecycle pause');
  wall.surface(pending);
  wall.artworkPainted();
  expect(send(), null, 'late artwork callback during reattach');
  expect(send(reconnect: true), false, 'reconnect while waiting');
  wall.surface(hidden);
  expect(send(), null, 'frame arrived after screen turned off');
  wall.surface(pending);
  expect(send(), null, 'second reattach');
  wall.surface(shown);
  expect(send(), true, 'new surface with cached artwork');
  expect(send(reconnect: true), true, 'reconnect after new frame');

  final preview = WallpaperReadiness()..artworkPainted();
  expect(preview.update(visible: true), null, 'unknown surface');
  preview.surface({'visible': true});
  expect(preview.update(visible: true), true, 'legacy preview');
}
