part of 'home.dart';

class _WeatherCard extends StatefulWidget {
  final FolioLanguages lang;
  const _WeatherCard(this.service, this.lang);
  final WeatherService service;
  @override
  State<_WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<_WeatherCard>
    with WidgetsBindingObserver {
  bool foreground = true, shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    shown = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  void _sync() => widget.service.setVisible(this, shown && foreground);

  @override
  void didUpdateWidget(_WeatherCard old) {
    super.didUpdateWidget(old);
    if (old.service != widget.service) {
      old.service.setVisible(this, false);
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.service.setVisible(this, false);
    super.dispose();
  }

  Future<void> choose() async {
    final city = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(),
      builder: (_) => _CitySheet(widget.lang, widget.service.api),
    );
    if (!mounted) return;
    if (city is WeatherCity) {
      widget.service.refresh(select: city);
    } else if (city == true) {
      widget.service.refresh(useLocation: true);
    }
  }

  IconData icon(Conditions weather) => switch (weather.code) {
    0 || 1 => weather.day ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
    45 || 48 => Icons.foggy,
    71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit,
    >= 95 => Icons.thunderstorm_outlined,
    >= 51 => Icons.water_drop_outlined,
    _ => Icons.cloud_outlined,
  };

  @override
  Widget build(BuildContext context) => PanelListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final service = widget.service;
      final w = service.current;
      final stamp = w == null
          ? ''
          : DateFormat('MM/dd HH:mm', 'en').format(w.at);
      final detail =
          (w == null ? service.locationHint : null) ??
          (service.failed
              ? (w == null ? 'Tap to retry' : 'Cached · $stamp')
              : service.loading
              ? 'Updating…'
              : stamp);
      return Column(
        children: [
          tap(
            () => service.refresh(force: true),
            Row(
              children: [
                SizedBox(
                  width: 114,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: txt(
                      w == null ? '—°C' : '${w.temperature.round()}°C',
                      43,
                    ),
                  ),
                ),
                if (w != null) Icon(icon(w), size: 45, color: ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(child: txt(service.city?.name ?? 'Local')),
                          const Icon(Icons.expand_more, size: 18, color: rose),
                        ],
                      ),
                      txt(
                        w?.description ??
                            (service.failed ? 'Unavailable' : 'Loading…'),
                        16,
                        true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          row([
            tap(
              choose,
              SizedBox(
                height: 34,
                child: Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 16, color: rose),
                    txt(' Open-Meteo', 12, true),
                  ],
                ),
              ),
            ),
            tap(
              () {
                if (!service.loading) service.refresh(force: true);
              },
              SizedBox(
                height: 34,
                child: Row(
                  children: [
                    txt(detail, 12, true, service.failed ? rose : ink),
                    const SizedBox(width: 6),
                    const Icon(Icons.refresh, size: 17, color: rose),
                  ],
                ),
              ),
            ),
          ]),
        ],
      );
    },
  );
}

class _CitySheet extends StatefulWidget {
  final FolioLanguages lang;
  const _CitySheet(this.lang, this.api);
  final OpenMeteo api;
  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  final input = TextEditingController();
  List<WeatherCity> results = [];
  String? message;
  int generation = 0;
  Future<void> search() async {
    final query = input.text.trim();
    final ticket = ++generation;
    setState(() {
      results = [];
      message = query.runes.length < 2
          ? widget.lang.menu.cityQueryShort
          : widget.lang.menu.citySearching;
    });
    if (query.runes.length < 2) return;
    try {
      final list = await widget.api.search(
        query,
        language: widget.lang.menuLocale.languageCode,
      );
      if (!mounted || ticket != generation) return;
      setState(() {
        results = list;
        message = list.isEmpty ? widget.lang.menu.cityNotFound : null;
      });
    } catch (_) {
      if (mounted && ticket == generation)
        setState(() => message = widget.lang.menu.connectionFailed);
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        26,
        16,
        26,
        MediaQuery.viewInsetsOf(context).bottom + 8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row([
            title(widget.lang.menu.city, 34),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ]),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.my_location),
            title: txt(widget.lang.menu.useLocation, 17),
            onTap: () => Navigator.pop(context, true),
          ),
          TextField(
            controller: input,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) {
              generation++;
              if (message != null || results.isNotEmpty)
                setState(() {
                  message = null;
                  results = [];
                });
            },
            onSubmitted: (_) => search(),
            decoration: InputDecoration(
              hintText: widget.lang.menu.citySearch,
              suffixIcon: IconButton(
                tooltip: widget.lang.menu.search,
                onPressed: search,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: txt(message!, 15),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final city in results)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: txt(city.name, 19),
                    subtitle: txt(city.region, 14, true),
                    onTap: () => Navigator.pop(context, city),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: txt(widget.lang.menu.tokyo, 16, true),
                  onTap: () => Navigator.pop(context, WeatherCity.tokyo),
                ),
              ],
            ),
          ),
          txt('Open-Meteo  ·  GeoNames', 12, true),
        ],
      ),
    ),
  );
}
