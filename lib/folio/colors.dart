part of 'home.dart';

String _hex(int argb) => argb.toRadixString(16).substring(2).toUpperCase();

extension EditionColors on _HomeState {
  static const styles = {
    WallpaperThemeStyle.tonalSpot: 'Tonal Spot',
    WallpaperThemeStyle.spritz: 'Spritz',
    WallpaperThemeStyle.vibrant: 'Vibrant',
    WallpaperThemeStyle.expressive: 'Expressive',
    WallpaperThemeStyle.rainbow: 'Rainbow',
    WallpaperThemeStyle.fruitSalad: 'Fruit Salad',
  };

  Future<void> applyColors({bool manual = false}) async {
    palette.applied = (color: palette.colors[m.botan]!, style: palette.style);
    if (manual) unawaited(save());
    var sent = false;
    try {
      if (LauncherHost.available) {
        sent = await FolioPalette.topic.publish(palette.applied);
      }
    } catch (error) {
      debugPrint('FOLIO colors $error');
    }
    if (manual && mounted) {
      message(sent ? lang.menu.colorsSent : lang.menu.colorsPending);
    }
  }

  Widget colorSettings() {
    final menu = lang.menu;
    Widget swatch(bool botan, String name) {
      final color = palette.colors[botan]!;
      return Semantics(
        button: true,
        label: name,
        child: tap(
          () async {
            final result = await showModalBottomSheet<int>(
              context: context,
              isScrollControlled: true,
              backgroundColor: paper,
              shape: const RoundedRectangleBorder(),
              builder: (_) => _ColorEditor(
                menu,
                name,
                color,
                botan ? FolioPalette.botan : FolioPalette.ibuki,
              ),
            );
            if (mounted && result != null && result != color) {
              change(() => palette.colors[botan] = result);
            }
          },
          SizedBox(
            height: 48,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                txt('#${_hex(color)}', 15),
                const SizedBox(width: 12),
                Container(
                  width: 60,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Color(color),
                    border: Border.all(color: const Color(0x24153c4c)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return group(
      'Colors',
      lang.notes?.colorsHint,
      () => [
        setting('Ibuki', null, swatch(false, 'Ibuki')),
        setting('Botan', null, swatch(true, 'Botan')),
        setting(
          'Theme style',
          lang.notes?.styleHint,
          PopupMenuButton<WallpaperThemeStyle>(
            onSelected: (style) => change(() => palette.style = style),
            itemBuilder: (_) => [
              for (final entry in styles.entries)
                CheckedPopupMenuItem(
                  value: entry.key,
                  checked: entry.key == palette.style,
                  child: Text(entry.value),
                ),
            ],
            child: SizedBox(
              height: 46,
              child: Center(
                child: txt('${styles[palette.style]}  ⌄', 16, true),
              ),
            ),
          ),
        ),
        line(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Semantics(
            button: true,
            child: tap(
              () => applyColors(manual: true),
              Container(
                alignment: Alignment.center,
                height: 44,
                color: ink,
                child: txt(
                  'Apply now  ·  ${m.botan ? "Botan" : "Ibuki"}',
                  17,
                  true,
                  paper,
                ),
              ),
            ),
          ),
        ),
        line(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt('Sync on switch', 18),
                    if (lang.notes case final notes?)
                      Text(
                        notes.syncColorsHint,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff617578),
                        ),
                      ),
                  ],
                ),
              ),
              check(palette.sync, (value) => palette.sync = value),
            ],
          ),
        ),
      ],
    );
  }
}

class _ColorEditor extends StatefulWidget {
  const _ColorEditor(this.menu, this.label, this.initial, this.original);
  final DesktopStrings menu;
  final String label;
  final int initial, original;

  @override
  State<_ColorEditor> createState() => _ColorEditorState();
}

class _ColorEditorState extends State<_ColorEditor> {
  late int color = widget.initial;
  late final field = TextEditingController(text: _hex(color));
  bool valid = true;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void preview(int value) => setState(() {
    color = value;
    field.text = _hex(value);
    valid = true;
  });

  Widget channel(String label, int shift) {
    final value = color >> shift & 255;
    return Row(
      children: [
        txt(label, 17),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            max: 255,
            activeColor: ink,
            onChanged: (v) =>
                preview((color & ~(255 << shift)) | (v.round() << shift)),
          ),
        ),
        SizedBox(width: 37, child: txt('$value', 15)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          18,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row([
                Expanded(child: txt(widget.label, 22)),
                action(menu.colorDefault, () => preview(widget.original)),
              ]),
              gap(10),
              Row(
                children: [
                  Container(
                    width: 86,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Color(color),
                      border: Border.all(color: const Color(0x24153c4c)),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: TextField(
                      controller: field,
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        prefixText: '# ',
                        errorText: valid ? null : menu.invalidColor,
                        errorMaxLines: 2,
                      ),
                      onChanged: (s) => setState(() {
                        final hex = s.trim().replaceFirst(RegExp(r'^#'), '');
                        valid = RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex);
                        if (valid)
                          color = 0xff000000 | int.parse(hex, radix: 16);
                      }),
                    ),
                  ),
                ],
              ),
              gap(12),
              channel('R', 16),
              channel('G', 8),
              channel('B', 0),
              line(),
              row([
                action(menu.cancel, () => Navigator.pop(context)),
                if (valid)
                  action(menu.saveCheck, () => Navigator.pop(context, color))
                else
                  txt(menu.saveCheck, 16, true, const Color(0xff9aacad)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
