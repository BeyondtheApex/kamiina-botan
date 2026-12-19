part of 'home.dart';

extension _LanguageLabels on FolioLanguages {
  Widget hint(String? value) => value == null
      ? const SizedBox.shrink()
      : Text(value, style: const TextStyle(fontSize: 13, color: ink));

  String cardLabel(String key) => switch (key) {
    'Weather' => menu.weather,
    'Calendar' => menu.calendar,
    'Music' => menu.music,
    'Battery' => menu.battery,
    'Health' => menu.health,
    'System widget' => menu.systemWidget,
    _ => key,
  };
}

extension LanguageSettings on _HomeState {
  Widget languageSettings() => group(
    'Language',
    lang.notes?.languageHint,
    () => [
      setting(
        'Notes',
        lang.notes?.notesHint,
        _languagePicker(
          lang.notesLocale,
          (value) => lang.notesLocale = value,
          allowHidden: true,
        ),
      ),
      setting(
        'Menus',
        lang.notes?.menusHint,
        _languagePicker(
          lang.menuLocale,
          (value) => lang.menuLocale = value!,
          allowHidden: false,
        ),
      ),
    ],
  );

  Widget _languagePicker(
    Locale? current,
    ValueChanged<Locale?> select, {
    required bool allowHidden,
  }) {
    final labels = <Locale?, String>{
      for (final locale in FolioLanguages.locales)
        locale: lookupDesktopStrings(locale).languageName,
      if (allowHidden) null: 'Hidden',
    };
    if (labels.length > 3) {
      return PopupMenuButton<Locale>(
        onSelected: (locale) => change(() => select(locale)),
        itemBuilder: (_) => [
          for (final entry in labels.entries)
            if (entry.key != null)
              CheckedPopupMenuItem(
                value: entry.key,
                checked: entry.key == current,
                child: Text(entry.value),
              )
            else
              CheckedPopupMenuItem(
                checked: current == null,
                onTap: () => change(() => select(null)),
                child: Text(entry.value),
              ),
        ],
        child: SizedBox(
          width: 158,
          height: 44,
          child: Align(
            alignment: Alignment.centerRight,
            child: txt('${labels[current]}  ⌄', 16, true),
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 202),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: _choices(labels, current, select),
      ),
    );
  }

  Widget _choices<T>(
    Map<T, String> labels,
    T current,
    ValueChanged<T> select,
  ) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final option in labels.entries)
        Semantics(
          button: true,
          selected: option.key == current,
          child: tap(
            () => change(() => select(option.key)),
            Container(
              alignment: Alignment.center,
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: option.key == current ? rose : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: txt(
                option.value,
                15,
                false,
                option.key == current ? rose : ink,
              ),
            ),
          ),
        ),
    ],
  );
}
