part of 'home.dart';

/// All readings are foreground snapshots. No measurements go into profile storage.
class _HealthCard extends StatefulWidget {
  const _HealthCard({required this.active});
  final bool active;
  @override
  State<_HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<_HealthCard> with WidgetsBindingObserver {
  static const channel = OptionalMethodChannel(
    'dev.flutterlauncher/folio-health',
  );
  bool hardware = false, requesting = false;
  int generation = 0;
  Map<String, dynamic> data = const {};
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.active) read();
  }

  @override
  void didUpdateWidget(_HealthCard old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      if (widget.active) {
        read();
      } else {
        stop();
      }
    }
  }

  void stop() {
    generation++;
    timer?.cancel();
    data = const {};
    if (LauncherHost.available)
      unawaited(channel.invokeMethod<void>('stop').catchError((Object _) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.active && !requesting) {
      read();
    }
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden)
      stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop();
    super.dispose();
  }

  Future<void> read({bool ask = false}) async {
    if (!mounted || !widget.active || requesting) return;
    timer?.cancel();
    final serial = ++generation;
    Map<String, dynamic>? result;
    try {
      if (ask) {
        requesting = true;
        try {
          await channel.invokeMethod<bool>('request', hardware);
        } finally {
          requesting = false;
        }
        if (!mounted || !widget.active) return;
        if (serial != generation) {
          await read();
          return;
        }
      }
      result = await channel.invokeMapMethod<String, dynamic>('read', hardware);
    } on PlatformException {
      result = {'state': 'unavailable'};
    }
    if (!mounted || serial != generation || !widget.active) return;
    setState(() => data = result ?? {'state': 'unsupported'});
    if (data['state'] == 'day' || data['state'] == 'boot') {
      timer = Timer(const Duration(minutes: 1), read);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = data['state'];
    final steps = data['steps'] as num?, meters = data['meters'] as num?;
    final granted = state == 'day' || state == 'boot';
    final need = state == 'health' || state == 'motion';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (granted && (steps != null || meters != null)) ...[
          row([
            if (steps != null)
              Flexible(
                child: txt(NumberFormat.decimalPattern('en').format(steps), 38),
              ),
            if (steps != null)
              txt(
                state == 'day'
                    ? context.strings.stepsToday
                    : context.strings.stepsSinceBoot,
                14,
                true,
              ),
            if (meters != null)
              Flexible(
                child: txt(
                  '${(meters / 1000).toStringAsFixed(2)} km',
                  18,
                  true,
                  rose,
                ),
              ),
          ]),
        ] else
          Text(switch (state) {
            'health' => context.strings.healthAccess,
            'motion' => context.strings.counterAccess,
            'day' => context.strings.noActivity,
            'unsupported' => context.strings.unsupportedActivity,
            'unavailable' => context.strings.activityUnavailable,
            _ => context.strings.loading,
          }, style: const TextStyle(color: ink, fontSize: 15)),
        row([
          if (need)
            action(context.strings.allowAccess, () => read(ask: true))
          else if (state != null && state != 'unsupported')
            action(context.strings.refresh, read),
          if (hardware ||
              state == 'health' ||
              state == 'day' ||
              state == 'unavailable')
            action(
              hardware ? 'Health Connect ↗' : context.strings.stepCounter,
              () {
                setState(() {
                  hardware = !hardware;
                  data = const {};
                });
                read();
              },
            ),
        ]),
      ],
    );
  }
}
