part of 'home.dart';

class _Folder extends Entry {
  _Folder(this.keyId, String name, String initial, this.members)
    : super(name, name, Icons.folder_outlined, rose, group: initial);
  final String keyId;
  final Set<String> members;
  @override
  String get id => keyId;
}

class _Library {
  final folders = <_Folder>[];
  final favorites = <String>{};
  final hidden = <String>{};
  final outsideIndex = <String>{};

  void restore(Object? raw) {
    final data = raw is Map ? raw : const {};
    Set<String> ids(Object? values) =>
        values is List ? values.whereType<String>().toSet() : <String>{};
    favorites
      ..clear()
      ..addAll(ids(data['pins']));
    outsideIndex
      ..clear()
      ..addAll(ids(data['outsideIndex']));
    hidden
      ..clear()
      ..addAll(ids(data['hidden']));
    folders.clear();
    if (data['folders'] is List) {
      for (final row in (data['folders'] as List).whereType<Map>()) {
        if (row['id'] is String && row['name'] is String) {
          folders.add(
            _Folder(
              row['id'],
              row['name'],
              row['group'] as String? ?? '#',
              ids(row['members']),
            ),
          );
        }
      }
    }
  }

  Map<String, Object> encode() => {
    'pins': favorites.toList(),
    'hidden': hidden.toList(),
    'outsideIndex': outsideIndex.toList(),
    'folders': [
      for (final f in folders)
        {
          'name': f.name,
          'id': f.id,
          'group': f.initial,
          'members': f.members.toList(),
        },
    ],
  };

  void sort() => folders.sort((a, b) => a.name.compareTo(b.name));
  void dissolve(_Folder f) {
    favorites.remove(f.id);
    outsideIndex.remove(f.id);
    hidden.remove(f.id);
    folders.removeWhere((other) => other.id == f.id);
  }

  List<Entry> contents(List<Entry> apps, [_Folder? f]) {
    final ids = f?.members ?? favorites;
    final byId = {for (final app in apps) app.id: app};
    return [
      for (final id in ids)
        if (byId[id] case final app?) app,
    ];
  }
}

extension LibraryActions on _HomeState {
  Future<T?> sheet<T>(WidgetBuilder builder) {
    focus.unfocus();
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(),
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          14,
          24,
          MediaQuery.viewInsetsOf(c).bottom + 14,
        ),
        child: SafeArea(top: false, child: builder(c)),
      ),
    );
  }

  Future<_Folder?> nameFolder({_Folder? old, Entry? first}) async {
    final name = await sheet<String>(
      (c) => _FolderName(
        lang,
        old?.name,
        library.folders
            .where((f) => f != old)
            .map((f) => f.name.toLowerCase())
            .toSet(),
      ),
    );
    if (!mounted || name == null) return null;
    String? group;
    if (LauncherHost.available) {
      try {
        group = await const OptionalMethodChannel(
          'dev.flutterlauncher/folio-index',
        ).invokeMethod<String>('initial', name);
      } on PlatformException {
        group = null;
      }
    }
    if (!mounted) return null;
    final folder = _Folder(
      old?.id ?? 'folder:${DateTime.now().microsecondsSinceEpoch}',
      name,
      group ?? name.characters.first.toUpperCase(),
      old?.members ?? {if (first != null) first.id},
    );
    updateLibrary(() {
      if (old != null) library.folders.removeWhere((f) => f.id == old.id);
      library.folders.add(folder);
    });
    return folder;
  }

  Future<void> folderMenu(_Folder folder) async {
    final choice = await sheet<String>(
      (c) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _heading(folder),
            StatefulBuilder(
              builder: (_, refresh) =>
                  Column(children: _placement(folder, refresh)),
            ),
            _option(lang.menu.manageApps, () => Navigator.pop(c, 'members')),
            _option(lang.menu.rename, () => Navigator.pop(c, 'rename')),
            _option(
              lang.menu.dissolveFolder,
              () => Navigator.pop(c, 'remove'),
              danger: true,
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'members':
        await members(folder);
      case 'rename':
        await nameFolder(old: folder);
      case 'remove':
        final yes = await sheet<bool>(
          (c) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _heading(folder),
              Text(lang.menu.dissolveWarning),
              gap(18),
              row([
                action(lang.menu.cancel, () => Navigator.pop(c)),
                action(lang.menu.dissolve, () => Navigator.pop(c, true)),
              ]),
            ],
          ),
        );
        if (yes == true && mounted)
          updateLibrary(() {
            library.dissolve(folder);
            pins = pins.where((id) => id != folder.id).toList();
          });
    }
  }

  Future<void> destinations(Entry app) async {
    final create = await sheet<bool>(
      (c) => StatefulBuilder(
        builder: (c, refresh) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row([
                title(lang.menu.addTo, 32),
                action(lang.menu.done, () => Navigator.pop(c)),
              ]),
              ..._placement(app, refresh),
              for (final folder in library.folders)
                _membership(folder.name, folder.members, app.id, refresh),
              _option(lang.menu.newFolder, () => Navigator.pop(c, true)),
            ],
          ),
        ),
      ),
    );
    if (create == true && mounted) await nameFolder(first: app);
  }

  List<Widget> _placement(Entry entry, StateSetter refresh) => [
    _membership(
      lang.menu.index,
      library.outsideIndex,
      entry.id,
      refresh,
      inverted: true,
    ),
    if (entry is! _Folder)
      _membership(lang.menu.favorites, library.favorites, entry.id, refresh),
  ];

  Widget _membership(
    String name,
    Set<String> ids,
    String id,
    StateSetter refresh, {
    bool inverted = false,
  }) {
    final checked = ids.contains(id) != inverted;
    void toggle() {
      updateLibrary(() => _toggle(ids, id));
      refresh(() {});
    }

    return Semantics(
      checked: checked,
      child: _option(
        name,
        toggle,
        trailing: Icon(
          checked ? Icons.check_box_outlined : Icons.check_box_outline_blank,
          size: 20,
          color: checked ? rose : ink,
        ),
      ),
    );
  }

  Future<void> members(_Folder? folder) async {
    String term = '';
    final ids = folder?.members ?? library.favorites;
    await sheet<void>(
      (c) => StatefulBuilder(
        builder: (c, refresh) {
          final hits = lookup(apps, term);
          final sorted = [
            ...hits.where((a) => ids.contains(a.id)),
            ...hits.where((a) => !ids.contains(a.id)),
          ];
          return FractionallySizedBox(
            heightFactor: .85,
            child: Column(
              children: [
                row([
                  Expanded(child: txt(folder?.name ?? lang.menu.favorites, 26)),
                  action(lang.menu.done, () => Navigator.pop(c)),
                ]),
                TextField(
                  onChanged: (v) => refresh(() => term = v),
                  decoration: InputDecoration(
                    hintText: folder == null
                        ? lang.menu.findAppOrFolder
                        : lang.menu.findApp,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: sorted.length,
                    itemBuilder: (c, i) {
                      final a = sorted[i];
                      return _membership(
                        '${a is _Folder ? "▸  " : ""}${a.launcherLabel(c.strings)}',
                        ids,
                        a.id,
                        refresh,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> restoreIndex() async {
    await sheet<void>(
      (c) => StatefulBuilder(
        builder: (c, refresh) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row([
                title(lang.menu.index, 32),
                action(lang.menu.done, () => Navigator.pop(c)),
              ]),
              for (final a in [
                ...library.folders,
                ...apps,
              ].where((e) => library.outsideIndex.contains(e.id)))
                _option(a.launcherLabel(c.strings), () {
                  updateLibrary(() => library.outsideIndex.remove(a.id));
                  refresh(() {});
                }, trailing: txt(lang.menu.restore, 16, true, rose)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> manageLibrary() async {
    await sheet<void>(
      (c) => StatefulBuilder(
        builder: (c, refresh) {
          Future<void> after(Future<void> task) async {
            await task;
            if (c.mounted) refresh(() {});
          }

          final hiddenApps = allApps.where(
            (a) => library.hidden.contains(a.id),
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row([
                  title(lang.menu.folders, 34),
                  action(lang.menu.createFolder, () async {
                    final created = await nameFolder();
                    if (c.mounted && created != null)
                      await after(members(created));
                  }),
                ]),
                _option(
                  lang.menu.favorites,
                  () => after(members(null)),
                  trailing: txt(
                    '${library.contents(apps).length}   ↗',
                    17,
                    true,
                    rose,
                  ),
                ),
                if (library.outsideIndex.any(
                  (id) =>
                      library.folders.any((f) => f.id == id) ||
                      apps.any((a) => a.id == id),
                ))
                  _option(lang.menu.outsideIndex, () => after(restoreIndex())),
                for (final f in library.folders)
                  GestureDetector(
                    onLongPress: () => after(folderMenu(f)),
                    child: _option(
                      f.name,
                      () => after(members(f)),
                      trailing: txt(
                        '${library.contents(apps, f).length}   ↗',
                        17,
                        true,
                      ),
                    ),
                  ),
                if (library.folders.isNotEmpty)
                  lang.hint(lang.notes?.foldersHint),
                if (hiddenApps.isNotEmpty) ...[
                  gap(20),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: txt(lang.menu.hiddenApps, 23, true, rose),
                  ),
                  for (final app in hiddenApps)
                    _option(app.launcherLabel(c.strings), () {
                      updateLibrary(() => library.hidden.remove(app.id));
                      refresh(() {});
                    }, trailing: txt(lang.menu.restore, 16, true, rose)),
                ],
                action(lang.menu.doneCheck, () => Navigator.pop(c)),
              ],
            ),
          );
        },
      ),
    );
  }

  void _toggle(Set<String> set, String id) {
    if (!set.remove(id)) set.add(id);
  }

  Widget _heading(Entry app, {Widget? edit, Widget? add}) => SizedBox(
    height: 68,
    child: Row(
      children: [
        if (app is _Folder)
          Icon(Icons.folder_outlined, color: rose, size: 30)
        else
          AppIcon(app, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            app.launcherLabel(context.strings),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              height: 1.15,
              fontFamily: 'serif',
              color: ink,
            ),
          ),
        ),
        ?edit,
        ?add,
      ],
    ),
  );

  Widget _option(
    String name,
    VoidCallback? fn, {
    Widget? trailing,
    bool danger = false,
  }) => Column(
    children: [
      line(),
      ListTile(
        enabled: fn != null,
        contentPadding: EdgeInsets.zero,
        title: txt(
          name,
          17,
          false,
          fn == null
              ? const Color(0xff92a19f)
              : danger
              ? rose
              : ink,
        ),
        trailing: trailing,
        onTap: fn,
      ),
    ],
  );
}

class _FolderName extends StatefulWidget {
  const _FolderName(this.lang, this.name, this.taken);
  final FolioLanguages lang;
  final String? name;
  final Set<String> taken;
  @override
  State<_FolderName> createState() => _FolderNameState();
}

class _FolderNameState extends State<_FolderName> {
  late String name = widget.name ?? '';
  @override
  Widget build(BuildContext context) {
    final duplicate =
        widget.taken.contains(name.toLowerCase()) ||
        FolioLanguages.locales.any(
          (l) =>
              lookupDesktopStrings(l).favorites.toLowerCase() ==
              name.toLowerCase(),
        );
    void submit() {
      if (name.isNotEmpty && !duplicate) Navigator.pop(context, name);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([
          title(widget.lang.menu.folder, 32),
          action(widget.lang.menu.saveCheck, submit),
        ]),
        TextFormField(
          initialValue: widget.name,
          autofocus: true,
          maxLength: 64,
          onChanged: (v) => setState(() => name = v.trim()),
          onFieldSubmitted: (_) => submit(),
          decoration: InputDecoration(
            hintText: widget.lang.menu.folderName,
            errorText: duplicate ? widget.lang.menu.nameTaken : null,
          ),
        ),
      ],
    );
  }
}
