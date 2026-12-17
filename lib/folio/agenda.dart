part of 'home.dart';

extension TodayAgenda on _HomeState {
  Widget calendarGrid() {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, monthOpen ? 1 : now.day);
    final start = first.day - first.weekday + 1;
    final rows = monthOpen
        ? ((DateTime(now.year, now.month + 1, 0).day - start + 1) / 7).ceil()
        : 1;
    return AnimatedSize(
      duration: const Duration(milliseconds: 190),
      alignment: Alignment.topCenter,
      child: Column(
        children: [
          Row(
            children: [
              for (final day in 'MTWTFSS'.split(''))
                Expanded(child: Center(child: txt(day, 13, true))),
            ],
          ),
          for (int r = 0; r < rows; r++)
            Row(
              children: [
                for (int j = 0; j < 7; j++)
                  Expanded(
                    child: dateButton(
                      DateTime(now.year, now.month, start + 7 * r + j),
                      now,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget dateButton(DateTime date, DateTime now) {
    final today = DateUtils.isSameDay(date, now);
    return Semantics(
      label: DateFormat('yyyy-MM-dd').format(date),
      button: true,
      child: tap(
        () => sheet<void>((_) => _Agenda(lang, date)),
        SizedBox(
          height: 42,
          child: Center(
            child: CircleAvatar(
              radius: 16,
              backgroundColor: today ? ink : Colors.transparent,
              child: txt(
                '${date.day}',
                17,
                false,
                today
                    ? paper
                    : date.month == now.month
                    ? ink
                    : const Color(0xff879799),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> sortCards() async {
    final order = [...cardOrder];
    final enabled = sections.toSet();
    final result = await sheet<List<String>>(
      (c) => StatefulBuilder(
        builder: (c, refresh) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row([
              title(lang.menu.today, 32),
              action(lang.menu.saveCheck, () => Navigator.pop(c, order)),
            ]),
            lang.hint(lang.notes?.orderHint),
            Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                onReorderItem: (a, b) =>
                    refresh(() => order.insert(b, order.removeAt(a))),
                children: [
                  for (final (i, k) in order.indexed)
                    ListTile(
                      key: ValueKey(k),
                      contentPadding: EdgeInsets.zero,
                      leading: Checkbox(
                        value: enabled.contains(k),
                        activeColor: ink,
                        shape: const RoundedRectangleBorder(),
                        onChanged: (_) => refresh(() {
                          if (!enabled.remove(k)) enabled.add(k);
                        }),
                      ),
                      onTap: () => refresh(() {
                        if (!enabled.remove(k)) enabled.add(k);
                      }),
                      title: txt(lang.cardLabel(k), 19),
                      trailing: ReorderableDragStartListener(
                        index: i,
                        child: const SizedBox.square(
                          dimension: 46,
                          child: Icon(Icons.drag_handle, color: ink),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null)
      change(() {
        cardOrder = result;
        sections = result.where(enabled.contains).toList();
      });
  }
}

class _Agenda extends StatefulWidget {
  final FolioLanguages lang;
  const _Agenda(this.lang, this.day);
  final DateTime day;
  @override
  State<_Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<_Agenda> {
  late Future<List<Map<Object?, Object?>>> pending = read(false);
  static const operation = 'calendar.listCalendars';
  Future<List<Map<Object?, Object?>>> read(bool ask) async {
    if (!LauncherHost.available) throw PlatformException(code: 'unsupported');
    var status = await LauncherHost.accessStatus(operation);
    if (ask && status['system'] == 'settings_required') {
      await LauncherHost.invoke<void>('access.openSettings', {
        'operation': operation,
      });
    } else if (ask && status['system'] != 'granted') {
      status = await LauncherHost.requestAccess(operation);
    }
    if (status['system'] != 'granted')
      throw PlatformException(code: 'permission_missing');
    final calendars = await LauncherHost.calendars();
    if (calendars.isEmpty) throw PlatformException(code: 'no_calendars');
    final d = widget.day;
    final results = <Map<Object?, Object?>>[];
    final ids = calendars.map((c) => c['id'] as int).toList();
    for (int i = 0; i < ids.length; i += 10) {
      final group = ids.skip(i).take(10).toList();
      results.addAll(
        await LauncherHost.events(
          calendarIds: group,
          start: d,
          end: DateTime(d.year, d.month, d.day + 1),
          allDayStart: DateTime.utc(d.year, d.month, d.day),
          allDayEnd: DateTime.utc(d.year, d.month, d.day + 1),
          fields: const ['allDay', 'title'],
          limit: 100,
        ),
      );
    }
    results.sort(
      (a, b) => (a['startMs'] as int).compareTo(b['startMs'] as int),
    );
    return results;
  }

  String time(Map e) {
    if (e['allDay'] == true) return widget.lang.menu.allDay;
    final start = DateTime.fromMillisecondsSinceEpoch(e['startMs'] as int);
    if (start.isBefore(widget.day)) return widget.lang.menu.ongoing;
    return DateFormat('HH:mm').format(start);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([
          txt(
            DateFormat(
              widget.lang.menu.agendaDate,
              widget.lang.menu.localeName,
            ).format(widget.day),
            26,
          ),
          action(widget.lang.menu.done, () => Navigator.pop(context)),
        ]),
        line(),
        gap(14),
        FutureBuilder<List<Map<Object?, Object?>>>(
          future: pending,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done)
              return const LinearProgressIndicator();
            if (s.hasError) {
              final code = s.error is PlatformException
                  ? (s.error as PlatformException).code
                  : 'error';
              final permission = code == 'permission_missing';
              return Column(
                children: [
                  Text(
                    permission
                        ? widget.lang.menu.allowCalendarHint
                        : code == 'no_calendars'
                        ? widget.lang.menu.noCalendars
                        : widget.lang.menu.loadEventsFailed,
                  ),
                  action(
                    permission
                        ? widget.lang.menu.allowCalendar
                        : widget.lang.menu.retryAction,
                    () => setState(() => pending = read(permission)),
                  ),
                ],
              );
            }
            if (s.data!.isEmpty) return Text(widget.lang.menu.noEvents);
            return Column(
              children: [
                for (final e in s.data!)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: txt(time(e), 16, true, rose),
                    title: Text(
                      (e['title'] as String?)?.trim().isNotEmpty == true
                          ? e['title'] as String
                          : widget.lang.menu.untitledEvent,
                    ),
                  ),
              ],
            );
          },
        ),
        gap(16),
      ],
    ),
  );
}
