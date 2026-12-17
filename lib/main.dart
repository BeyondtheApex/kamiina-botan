import 'package:flutter/widgets.dart';
import 'package:launcher_sdk/launcher_sdk.dart';

import 'app_directory.dart';
import 'folio/home.dart';
import 'folio/river.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LauncherMetrics.startFrameTimings();
  runApp(const AppDirectory(child: FolioHome()));
}

@pragma('vm:entry-point')
void wallpaperMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FolioWallpaper());
}
