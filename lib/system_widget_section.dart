import 'desktop_strings.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:launcher_sdk/launcher_sdk.dart';
import 'package:material_ui/material_ui.dart';

class SystemWidgetSection extends StatefulWidget {
  const SystemWidgetSection({super.key, required this.visible});
  final bool visible;
  @override
  State<SystemWidgetSection> createState() => SystemWidgetSectionState();
}

class SystemWidgetSectionState extends State<SystemWidgetSection>
    with WidgetsBindingObserver {
  List<SystemWidgetPlacement> _items = [];
  int _refresh = 0;
  String? _error;
  late final StreamSubscription<void> _changes;

  void publish(List<SystemWidgetPlacement> items, String? error) {
    setState(() {
      _items = items;
      _error = error;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changes = LauncherWidgets.changes.listen(
      (_) => refresh(),
      onError: (Object error) {
        if (mounted) publish(_items, error.toString());
      },
    );
  }

  @override
  void dispose() {
    _changes.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final request = ++_refresh;
    try {
      final items = await LauncherWidgets.list();
      if (mounted && request == _refresh) publish(items, null);
    } on PlatformException catch (error) {
      if (mounted && request == _refresh)
        publish(_items, error.message ?? error.code);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException catch (error) {
      if (mounted && error.code != 'cancelled') {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message ?? error.code)));
      }
    }
  }

  Future<void> choose() => _run(() async {
    final providers = await LauncherWidgets.providers();
    if (!mounted) return;
    final selected = await showDialog<SystemWidgetProvider>(
      context: context,
      builder: (context) => _ProviderPicker(providers: providers),
    );
    if (selected != null && mounted) await LauncherWidgets.bind(selected);
  });

  Future<void> _action(SystemWidgetPlacement placement, String operation) =>
      _run(() async {
        switch (operation) {
          case 'bind':
            if (placement.user >= 0) {
              await LauncherWidgets.bind(placement, handle: placement.handle);
            } else {
              final providers = (await LauncherWidgets.providers())
                  .where((p) => p.component == placement.component)
                  .toList();
              if (!mounted) return;
              if (providers.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.strings.installProvider)),
                );
                return;
              }
              final provider = await showDialog<SystemWidgetProvider>(
                context: context,
                builder: (c) => _ProviderPicker(providers: providers),
              );
              if (provider != null && mounted) {
                await LauncherWidgets.bind(provider, handle: placement.handle);
              }
            }
          case 'configure':
            await LauncherWidgets.configure(placement.handle);
          case 'resize':
            final min = placement.minHeight.clamp(1, 2000);
            final max = (placement.maxHeight == 0 ? 2000 : placement.maxHeight)
                .clamp(min, 2000);
            var height = placement.height.clamp(min, max);
            final size = await showDialog<int>(
              context: context,
              builder: (c) => StatefulBuilder(
                builder: (c, update) => AlertDialog(
                  title: Text(context.strings.widgetHeight),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$height dp'),
                      Slider(
                        value: height.toDouble(),
                        min: min.toDouble(),
                        max: max.toDouble(),
                        onChanged: (value) =>
                            update(() => height = value.round()),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text(context.strings.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(c, height),
                      child: Text(context.strings.save),
                    ),
                  ],
                ),
              ),
            );
            if (size != null)
              await LauncherWidgets.resize(placement.handle, size);
          case 'up':
          case 'down':
            final index = _items.indexWhere(
              (item) => item.handle == placement.handle,
            );
            if (index >= 0)
              await LauncherWidgets.move(
                placement.handle,
                index + (operation == 'up' ? -1 : 1),
              );
          case 'remove':
            await LauncherWidgets.release(placement.handle);
        }
      });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_error != null)
        TextButton(
          onPressed: refresh,
          child: Text(context.strings.retry('$_error')),
        ),
      for (final item in _items)
        Column(
          key: ValueKey(item.handle),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: context.strings.manage(item.label),
                  onSelected: (op) => _action(item, op),
                  itemBuilder: (c) => [
                    if (item != _items.first)
                      PopupMenuItem(
                        value: 'up',
                        child: Text(context.strings.moveUp),
                      ),
                    if (item != _items.last)
                      PopupMenuItem(
                        value: 'down',
                        child: Text(context.strings.moveDown),
                      ),
                    if (item.ready && item.configurable)
                      PopupMenuItem(
                        value: 'configure',
                        child: Text(context.strings.configureWidget),
                      ),
                    if (item.ready && item.resizable)
                      PopupMenuItem(
                        value: 'resize',
                        child: Text(context.strings.resize),
                      ),
                    PopupMenuItem(
                      value: 'remove',
                      child: Text(context.strings.removeWidget),
                    ),
                  ],
                ),
              ],
            ),
            if (item.ready && widget.visible)
              SystemWidgetView(placement: item)
            else if (item.ready)
              SizedBox(height: item.height.toDouble())
            else
              OutlinedButton(
                onPressed: () => _action(item, 'bind'),
                child: Text(context.strings.rebindWidget),
              ),
          ],
        ),
    ],
  );
}

class _ProviderPicker extends StatefulWidget {
  const _ProviderPicker({required this.providers});
  final List<SystemWidgetProvider> providers;

  @override
  State<_ProviderPicker> createState() => _ProviderPickerState();
}

class _ProviderPickerState extends State<_ProviderPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final entries = widget.providers
        .where(
          (item) =>
              item.label.toLowerCase().contains(query) ||
              item.component.toLowerCase().contains(query),
        )
        .toList();
    return AlertDialog(
      title: Text(context.strings.pickWidget),
      content: SizedBox(
        width: 380,
        height: MediaQuery.sizeOf(context).height * .55,
        child: Column(
          children: [
            TextField(
              decoration: InputDecoration(
                hintText: context.strings.searchProvider,
              ),
              onChanged: (value) =>
                  setState(() => query = value.toLowerCase().trim()),
            ),
            Expanded(
              child: entries.isEmpty
                  ? Center(child: Text(context.strings.noWidgetMatches))
                  : ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final item = entries[index];
                        return ListTile(
                          title: Text(item.label),
                          subtitle: Text(
                            '${item.component.split('/').first} · ${item.user}',
                          ),
                          onTap: () => Navigator.pop(context, item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.strings.cancel),
        ),
      ],
    );
  }
}
