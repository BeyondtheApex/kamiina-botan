part of 'home.dart';

extension AppActions on _HomeState {
  Future<void> appMenu(Entry app) async {
    final choice = await sheet<String>((c) {
      void choose(String key) => Navigator.pop(c, key);
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _heading(
              app,
              edit: IconButton(
                tooltip: lang.menu.editNames,
                icon: const Icon(Icons.edit_outlined, size: 20, color: ink),
                onPressed: () => choose('names'),
              ),
              add: IconButton(
                tooltip: lang.menu.addToFolder,
                icon: const Icon(Icons.add, color: rose),
                onPressed: () => choose('add'),
              ),
            ),
            _option(
              lang.menu.uninstallApp,
              app.canRequestUninstall ? () => choose('remove') : null,
              danger: true,
              trailing: app.canRequestUninstall
                  ? const Icon(Icons.delete_outline, color: rose, size: 20)
                  : txt(lang.menu.cannotUninstall, 13),
            ),
            _option(
              lang.menu.hideApp,
              () => choose('hide'),
              trailing: const Icon(
                Icons.visibility_off_outlined,
                size: 20,
                color: ink,
              ),
            ),
            _option(
              lang.menu.appInfo,
              app.component == null ? null : () => choose('details'),
              trailing: txt('↗', 19, true, rose),
            ),
          ],
        ),
      );
    });
    if (!mounted || choice == null) return;
    try {
      switch (choice) {
        case 'names':
          await sheet<void>((_) => _NameTags(lang, app));
        case 'add':
          await destinations(app);
        case 'hide':
          updateLibrary(() => library.hidden.add(app.id));
          message(lang.menu.hiddenNotice);
        case 'details':
          await LauncherHost.openAppDetails(app.component!, app.profile);
        case 'remove':
          await LauncherHost.requestUninstall(app.component!, app.profile);
      }
    } on PlatformException catch (e) {
      if (mounted && !['cancelled', 'not_completed'].contains(e.code))
        message(e.message ?? lang.menu.actionIncomplete);
    }
  }

  Future<void> showActions(Entry app) async {
    if (app.component == null) {
      message(lang.menu.noShortcuts);
      return;
    }
    late final results = LauncherShortcuts.list(app.component!, app.profile);
    final result = await sheet<LauncherShortcut>(
      (c) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _heading(app),
            FutureBuilder<List<LauncherShortcut>>(
              future: results,
              builder: (c, snapshot) {
                if (snapshot.hasError) {
                  final e = snapshot.error;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      e is PlatformException && e.code == 'home_role_required'
                          ? lang.menu.shortcutsDefaultRequired
                          : e is PlatformException
                          ? e.message ?? lang.menu.loadShortcutsFailed
                          : lang.menu.shortcutsUnsupported,
                    ),
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                if (snapshot.data!.isEmpty)
                  return Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(lang.menu.noPublishedShortcuts),
                  );
                return Column(
                  children: [
                    for (final item in snapshot.data!)
                      _option(
                        item.label,
                        item.enabled ? () => Navigator.pop(c, item) : null,
                        trailing: txt(
                          item.enabled ? '↗' : lang.menu.unavailable,
                          15,
                          true,
                          rose,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
    if (!mounted || result == null) return;
    try {
      await result.launch();
      if (mounted) home();
    } on PlatformException catch (e) {
      if (mounted) message(e.message ?? lang.menu.shortcutGone);
    }
  }

  Widget appGesture(Entry app, Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => launch(app),
      onLongPress: () => appMenu(app),
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (_) {
        appDragDistance = 0;
        closingAppRow = false;
      },
      onHorizontalDragUpdate: (details) {
        appDragDistance += details.delta.dx;
        if (appDragDistance < 0 &&
            (m.page == PageId.search || m.page == PageId.drawer)) {
          closingAppRow = true;
        }
        if (closingAppRow)
          m.jump(m.page, (1 + appDragDistance / span(m.page)).clamp(0, 1));
      },
      onHorizontalDragCancel: () {
        if (closingAppRow &&
            (m.page == PageId.drawer || m.page == PageId.search))
          m.settle(1);
        closingAppRow = false;
      },
      onHorizontalDragEnd: (d) {
        final speed = d.primaryVelocity ?? 0;
        if (closingAppRow) {
          closingAppRow = false;
          if (appDragDistance + speed * .12 < -span(m.page) * .5) {
            home();
          } else {
            m.settle(1);
          }
        } else if (appDragDistance > 42 ||
            (appDragDistance > 18 && speed > 450)) {
          showActions(app);
        }
      },
      child: child,
    );
  }

  Widget folderRow(_Folder folder, bool expanded, VoidCallback toggle) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => folderMenu(folder),
        onTap: toggle,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Icon(
                expanded ? Icons.folder_open_outlined : Icons.folder_outlined,
                size: 17,
                color: rose,
              ),
              const SizedBox(width: 6),
              Expanded(child: txt(folder.name, 17, true)),
              AnimatedRotation(
                turns: expanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(Icons.chevron_right, size: 17, color: ink),
              ),
            ],
          ),
        ),
      );

  Widget folderContents(_Folder folder) {
    final entries = library.contents(apps, folder);
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        children: [
          if (entries.isEmpty)
            SizedBox(
              height: 44,
              child: Center(
                child: txt(context.strings.emptyFolder, 14, true, rose),
              ),
            ),
          for (final entry in entries) item(entry),
        ],
      ),
    );
  }
}

class _NameTags extends StatefulWidget {
  final FolioLanguages lang;
  const _NameTags(this.lang, this.app);
  final Entry app;
  @override
  State<_NameTags> createState() => _NameTagsState();
}

class _NameTagsState extends State<_NameTags> {
  late final tags = {widget.app.name, ...widget.app.aliases}.toList();
  final field = TextEditingController();
  final editor = FocusNode();
  int? editing;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    field.dispose();
    editor.dispose();
    super.dispose();
  }

  bool commit() {
    final v = field.text.trim();
    if (v.isEmpty && editing == null) return true;
    final index = editing ?? tags.length;
    String? problem;
    if (v.isEmpty) problem = widget.lang.menu.enterName;
    if (index >= 17) problem = widget.lang.menu.aliasLimit;
    if (v.length > (index == 0 ? 128 : 64))
      problem = widget.lang.menu.tagTooLong;
    if (tags.asMap().entries.any((e) => e.key != index && e.value == v))
      problem = widget.lang.menu.duplicateTag;
    setState(() {
      error = problem;
      if (problem != null) return;
      if (editing == null) {
        tags.add(v);
      } else {
        tags[index] = v;
      }
      field.clear();
      editing = null;
    });
    return problem == null;
  }

  Future<void> save() async {
    if (busy || !commit()) return;
    if (tags.isEmpty || tags.skip(1).any((s) => s.length > 64)) {
      setState(() => error = widget.lang.menu.invalidTags);
      return;
    }
    setState(() => busy = true);
    try {
      final app = widget.app;
      if (app.component == null) throw StateError('preview');
      await LauncherHost.setAppNames(
        app.component!,
        app.profile,
        displayName: tags.first == app.systemLabel ? '' : tags.first,
        aliases: tags.skip(1).toList(),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e is PlatformException
              ? e.message
              : widget.lang.menu.saveNameFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row([
          title(widget.lang.menu.names, 34),
          action(
            busy ? widget.lang.menu.saving : widget.lang.menu.saveCheck,
            save,
          ),
        ]),
        widget.lang.hint(widget.lang.notes?.nameTagsHint),
        gap(14),
        DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: riverBank)),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    for (final (i, label) in tags.indexed)
                      DragTarget<int>(
                        onWillAcceptWithDetails: (d) =>
                            d.data != i && editing == null,
                        onAcceptWithDetails: (d) => setState(() {
                          final tag = tags.removeAt(d.data);
                          tags.insert(i, tag);
                        }),
                        builder: (c, over, _) => LongPressDraggable<int>(
                          data: i,
                          maxSimultaneousDrags: editing == null ? 1 : 0,
                          feedback: Material(
                            color: paper,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: txt(label, 18, true, rose),
                            ),
                          ),
                          childWhenDragging: Opacity(
                            opacity: .3,
                            child: Chip(label: Text(label)),
                          ),
                          child: InputChip(
                            selected: i == 0,
                            showCheckmark: false,
                            selectedColor: over.isEmpty ? ink : rose,
                            backgroundColor: over.isEmpty ? paper : riverBank,
                            deleteIconColor: i == 0 ? paper : ink,
                            shape: const RoundedRectangleBorder(),
                            label: txt(label, 15, false, i == 0 ? paper : ink),
                            onPressed: () => setState(() {
                              editing = i;
                              field.text = label;
                              editor.requestFocus();
                            }),
                            onDeleted: editing != null
                                ? null
                                : () => setState(() => tags.removeAt(i)),
                          ),
                        ),
                      ),
                  ],
                ),
                TextField(
                  controller: field,
                  focusNode: editor,
                  onSubmitted: (_) => commit(),
                  decoration: InputDecoration(
                    errorText: error,
                    hintText: editing != null
                        ? widget.lang.menu.editTag
                        : tags.isEmpty
                        ? widget.lang.menu.displayName
                        : widget.lang.menu.addAlias,
                    suffixIcon: IconButton(
                      icon: Icon(editing != null ? Icons.check : Icons.add),
                      onPressed: commit,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        action(
          widget.lang.menu.restoreName,
          () => setState(() {
            tags
              ..clear()
              ..add(widget.app.systemLabel ?? widget.app.name);
            editing = null;
            error = null;
            field.clear();
          }),
        ),
      ],
    ),
  );
}
