import 'package:flutter/widgets.dart';
import 'package:launcher_sdk/launcher_sdk.dart';

import 'package:launcher_sdk/src/launcher_automation.dart' show LauncherAutomation;

import 'app_directory.dart';
import 'folio/home.dart';
import 'folio/river.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!const bool.fromEnvironment('launcher.hosted')) LauncherAutomation().install();
  LauncherMetrics.startFrameTimings();
  runApp(const AppDirectory(child: FolioHome()));
}

@pragma('vm:entry-point')
void wallpaperMain() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!const bool.fromEnvironment('launcher.hosted')) LauncherAutomation().install();
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: FolioWallpaper(),
    ),
  );
}
