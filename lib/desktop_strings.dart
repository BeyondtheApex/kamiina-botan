import 'package:flutter/widgets.dart';

import 'l10n/desktop_strings.dart';
export 'l10n/desktop_strings.dart';

extension DesktopLocale on BuildContext {
  DesktopStrings get strings => DesktopStrings.of(this);
}
