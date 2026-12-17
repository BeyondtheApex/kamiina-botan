part of 'home.dart';

const _defaultCopy = [
  '01   B',
  'Spring',
  'Through the Blossoms',
  'Botan Kamiina Fully Blossoms When Drunk',
];

extension EditionEditors on _HomeState {
  Future<void> editCopy() async {
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(),
      builder: (_) => _CopyEditor(lang, copy),
    );
    if (mounted && result != null) change(() => copy = result);
  }

  Future<void> findPin({Entry? replace}) async {
    final chosen = await showModalBottomSheet<Entry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(),
      builder: (_) => _PinPicker(lang, apps, selected.map((a) => a.id).toSet()),
    );
    if (chosen == null || !mounted) return;
    final ids = selected.map((a) => a.id).toList();
    if (ids.contains(chosen.id)) return;
    if (replace == null) {
      if (ids.length >= 4) return;
      ids.add(chosen.id);
    } else {
      final i = ids.indexOf(replace.id);
      if (i < 0) return;
      ids[i] = chosen.id;
    }
    change(() {
      customPins = true;
      pins = ids;
    });
  }

  Widget favorites(List<Entry> items) => Column(
    children: [
      setting(
        'Shortcuts',
        lang.notes?.shortcutsHint,
        items.length < 4
            ? action('＋ Add', () => findPin())
            : txt('4 / 4', 15, true, rose),
      ),
      for (final (i, app) in items.indexed)
        Row(
          children: [
            SizedBox(width: 32, child: txt('0${i + 1}', 14, true, rose)),
            Expanded(
              child: tap(
                () => findPin(replace: app),
                SizedBox(
                  height: 46,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: txt(app.launcherLabel(context.strings), 17),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: lang.menu.removeShortcut,
              icon: const Icon(Icons.remove, size: 19, color: ink),
              onPressed: () => change(() {
                customPins = true;
                pins = items
                    .where((a) => a.id != app.id)
                    .map((a) => a.id)
                    .toList();
              }),
            ),
          ],
        ),
    ],
  );
}

class _CopyEditor extends StatefulWidget {
  final FolioLanguages lang;
  const _CopyEditor(this.lang, this.initial);
  final List<String> initial;
  @override
  State<_CopyEditor> createState() => _CopyEditorState();
}

class _CopyEditorState extends State<_CopyEditor> {
  late final fields = [
    for (final s in widget.initial) TextEditingController(text: s),
  ];
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        14,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row([
              title(widget.lang.menu.editCover, 36),
              action(
                widget.lang.menu.saveCheck,
                () => Navigator.pop(context, [
                  for (final f in fields) f.text.trim(),
                ]),
              ),
            ]),
            for (final (i, f) in fields.indexed)
              TextField(
                controller: f,
                maxLength: const [16, 24, 48, 72][i],
                textInputAction: i == 3
                    ? TextInputAction.done
                    : TextInputAction.next,
                decoration: InputDecoration(
                  labelText: [
                    widget.lang.menu.issue,
                    widget.lang.menu.season,
                    widget.lang.menu.mainTitle,
                    widget.lang.menu.verticalCaption,
                  ][i],
                  hintText: _defaultCopy[i],
                  counterText: '',
                  suffixIcon: IconButton(
                    tooltip: widget.lang.menu.clear,
                    onPressed: f.clear,
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ),
              ),
            row([
              action(widget.lang.menu.restoreText, () {
                for (final (i, f) in fields.indexed) {
                  f.text = _defaultCopy[i];
                }
              }),
              action(widget.lang.menu.cancel, () => Navigator.pop(context)),
            ]),
          ],
        ),
      ),
    ),
  );
}

class _PinPicker extends StatefulWidget {
  final FolioLanguages lang;
  const _PinPicker(this.lang, this.apps, this.pinned);
  final List<Entry> apps;
  final Set<String> pinned;
  @override
  State<_PinPicker> createState() => _PinPickerState();
}

class _PinPickerState extends State<_PinPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final results = query.isEmpty
        ? <Entry>[]
        : lookup(
            widget.apps,
            query,
          ).where((a) => !widget.pinned.contains(a.id)).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row([
              title(widget.lang.menu.shortcuts, 34),
              action(widget.lang.menu.cancel, () => Navigator.pop(context)),
            ]),
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => query = v.trim()),
              decoration: InputDecoration(
                hintText: widget.lang.menu.pinSearch,
                prefixIcon: Icon(Icons.search),
              ),
            ),
            if (query.isNotEmpty && results.isEmpty)
              Padding(
                padding: EdgeInsets.all(18),
                child: Text(widget.lang.menu.noAppsToAdd),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: results.length,
                itemBuilder: (context, i) {
                  final a = results[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: txt(a.launcherLabel(context.strings), 18),
                    trailing: const Icon(Icons.add, color: rose),
                    onTap: () => Navigator.pop(context, a),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
