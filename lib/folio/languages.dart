import 'package:flutter/widgets.dart';

import '../desktop_strings.dart';

/// Both choices use Flutter's generated locales. Null hides explanatory notes.
class FolioLanguages extends ChangeNotifier {
  static const locales = DesktopStrings.supportedLocales;
  static const _defaultNotes = Locale('zh');
  static const _defaultMenus = Locale('en');

  Locale? _notes = _defaultNotes;
  Locale _menus = _defaultMenus;
  Locale? get notesLocale => _notes;
  Locale get menuLocale => _menus;
  static final _translations = {
    for (final locale in locales) locale: lookupDesktopStrings(locale),
  };
  DesktopStrings get menu => _translations[_menus]!;
  DesktopStrings? get notes => _translations[_notes];

  set notesLocale(Locale? value) => _update(value, _menus);
  set menuLocale(Locale value) => _update(_notes, value);

  void _update(Locale? notes, Locale menus) {
    if (notes == _notes && menus == _menus) return;
    _notes = notes;
    _menus = menus;
    notifyListeners();
  }

  static Locale _resolve(Object? tag, Locale fallback) =>
      locales.where((l) => l.toLanguageTag() == tag).firstOrNull ?? fallback;

  void restore(Map data) => _update(
    data['notes'] == 'hidden' ? null : _resolve(data['notes'], _defaultNotes),
    _resolve(data['menuLanguage'], _defaultMenus),
  );

  Map<String, String> encode() => {
    'notes': _notes?.toLanguageTag() ?? 'hidden',
    'menuLanguage': _menus.toLanguageTag(),
  };
}
