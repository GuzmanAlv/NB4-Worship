part of 'main.dart';

String uid() => DateTime.now().microsecondsSinceEpoch.toString();
DateTime get now {
  final d = DateTime.now().toUtc().subtract(const Duration(hours: 5));
  return DateTime(
    d.year,
    d.month,
    d.day,
    d.hour,
    d.minute,
    d.second,
    d.millisecond,
    d.microsecond,
  );
}

String get today => dayKey(now);
RowData event(
  String date,
  String slot, {
  String? id,
  String? title,
  String time = '',
}) => {
  'id': id ?? '$date-$slot',
  'kind': 'event',
  'title': title ?? (slot == 'Sábado' ? 'Culto de sábado' : 'Culto · $slot'),
  'slot': slot,
  'date': date,
  'time': time.isEmpty ? slotTime(date, slot) : time,
  'items': [],
  'status': 'Pendiente',
};

class Store extends ChangeNotifier {
  Map<String, RowData> records = {};
  String? user;
  String name = '';
  bool admin = false, offline = false;
  bool get guest => user == null;
  String get scope => user ?? 'public';
  Timer? timer;
  Timer? _delayed;
  Future<void>? _inFlight;
  DateTime? _lastRead;
  int _generation = 0;
  RealtimeChannel? channel;
  List<RowData> all(String kind) => records.values
      .where((v) => v['kind'] == kind && (admin || v['status'] != 'Borrador'))
      .toList();
  void load() {
    _generation++;
    _delayed?.cancel();
    _lastRead = null;
    _inFlight = null;
    timer?.cancel();
    if (channel != null) client.removeChannel(channel!);
    user = client.auth.currentUser?.id;
    offline = false;
    admin = false;
    name = client.auth.currentUser?.email?.split('@').first ?? 'Invitado';
    final cache = prefs.getString('rows-$scope');
    final list = cache != null
        ? (jsonDecode(cache) as List).cast<RowData>()
        : <RowData>[];
    records = {for (final r in list) r['id']: r};
    {
      refresh();
      channel = client
          .channel('nb4-$scope')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'nb4_content',
            callback: (_) => onContentChanged(),
          )
          .subscribe();
    }
    timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      notifyListeners();
      if (offline) refresh();
    });
    notifyListeners();
  }

  void changed() => notifyListeners();
  void onTabChanged() {
    if (_inFlight != null || (_delayed?.isActive ?? false)) return;
    if (_lastRead != null &&
        DateTime.now().difference(_lastRead!) < const Duration(seconds: 20)) {
      return;
    }
    unawaited(refresh());
  }

  // A monthly schedule can produce dozens of Realtime messages in one burst.
  void onContentChanged() {
    _delayed?.cancel();
    _delayed = Timer(const Duration(milliseconds: 800), () async {
      final generation = _generation;
      await _inFlight;
      if (generation == _generation && !(_delayed?.isActive ?? false)) {
        await refresh();
      }
    });
  }

  Future<void> refresh() {
    _delayed?.cancel();
    final generation = _generation;
    return _inFlight ??= readContent().whenComplete(() {
      if (generation != _generation) return;
      _lastRead = DateTime.now();
      _inFlight = null;
    });
  }

  Future<void> readContent() async {
    final id = user;
    final generation = _generation;

    try {
      final role = id == null
          ? null
          : await client
                .from('nb4_access')
                .select('role')
                .eq('id', id)
                .maybeSingle();
      if (generation != _generation) return;
      final rows = <RowData>[];
      for (int i = 0; ; i += 500) {
        final batch = await client
            .from('nb4_content')
            .select('id,data')
            .order('id')
            .range(i, i + 499);
        rows.addAll(batch);
        if (batch.length < 500) break;
      }
      if (generation != _generation) return;
      admin = role?['role'] == 'admin';
      // A draft has a separate public schedule entry without songs or notes.
      records = {
        for (final r in rows)
          if (!(r['id'] as String).startsWith('schedule:'))
            r['id']: {...r['data'] as RowData, 'id': r['id']},
      };
      for (final r in rows) {
        if (!(r['id'] as String).startsWith('schedule:')) continue;
        final key = (r['id'] as String).substring(9);
        records.putIfAbsent(key, () => {...r['data'] as RowData, 'id': key});
      }
      offline = false;
      await cache();
    } catch (_) {
      if (generation == _generation) offline = true;
    }
    if (generation == _generation) notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    timer?.cancel();
    _delayed?.cancel();
    if (channel != null) client.removeChannel(channel!);
    super.dispose();
  }

  List<String> flags(String k) => prefs.getStringList('$scope-$k') ?? [];
  Future<void> toggle(String k, String id) async {
    final f = flags(k);
    if (!f.remove(id)) f.add(id);
    await prefs.setStringList('$scope-$k', f);
    if (k == 'saved') await cache();
    notifyListeners();
  }

  Future<void> cache() async {
    final saved = flags('saved');
    final rows = records.values.where(
      (r) => saved.contains(r['id']) || r['kind'] == 'verse',
    );
    await prefs.setString('rows-$scope', jsonEncode(rows.toList()));
  }

  Future<bool> program(
    List<RowData> edits, [
    List<RowData> deleted = const [],
  ]) async {
    if (!admin) return false;
    final changes = plan(records, edits, deleted, at: now);
    return await save(changes.put) && await save(changes.drop, remove: true);
  }

  Future<bool> save(List<RowData> rows, {bool remove = false}) async {
    if (!admin &&
        (guest ||
            rows.any((r) => r['kind'] != 'prayer' || r['owner'] != scope))) {
      say('Solo el administrador puede editar.');
      return false;
    }
    final session = scope;
    try {
      if (!guest && rows.isNotEmpty) {
        final batch = [
          ...rows,
          for (final r in rows)
            if (r['kind'] == 'event')
              event(
                r['date'],
                r['slot'],
                id: 'schedule:${r["id"]}',
                title: r['title'],
                time: r['time'],
              )..addAll({
                if (r['linked'] != null) 'linked': r['linked'],
                if (r['minutes'] != null) 'minutes': r['minutes'],
              }),
        ];
        if (remove) {
          await client
              .from('nb4_content')
              .delete()
              .inFilter('id', batch.map((r) => r['id']).toList());
        } else {
          await client.from('nb4_content').upsert([
            for (final r in batch) {'id': r['id'], 'data': r},
          ]);
        }
      }
      if (session != scope) return false;
      for (final r in rows) {
        if (remove) {
          records.remove(r['id']);
        } else {
          records[r['id']] = r;
        }
      }
      await cache();
      notifyListeners();
      return true;
    } catch (_) {
      say('No se pudo guardar. Revisa la conexión y tus permisos.');
      return false;
    }
  }

  // Keep the complete calendar available to the monthly editor and history.
  List<RowData> upcoming(DateTime first, int count, DateTime at) {
    final date = dayKey(at);
    final time = at.toIso8601String().substring(11, 16);
    return agenda(first, count).where((e) {
      if (e['status'] == 'Realizado') return false;
      final day = (e['date'] as String).compareTo(date);
      if (day != 0) return day > 0;
      final hour = e['time'] as String? ?? '';
      return hour.isEmpty || hour.compareTo(time) > 0;
    }).toList();
  }

  List<RowData> agenda(DateTime first, int count) {
    final entries = <String, RowData>{};
    for (int i = 0; i < count; i++) {
      final d = DateTime(first.year, first.month, first.day + i);
      if (d.weekday == 6) {
        final e = event(dayKey(d), 'Sábado');
        entries[e['id']] = e;
      }
    }
    final start = dayKey(first),
        end = dayKey(DateTime(first.year, first.month, first.day + count));
    for (final e in records.values.where((r) => r['kind'] == 'event')) {
      final String d = e['date'];
      if (d.compareTo(start) >= 0 && d.compareTo(end) < 0) {
        entries[e['id']] = (!admin && e['status'] == 'Borrador')
            ? {...e, 'status': 'Pendiente', 'items': [], 'notes': ''}
            : e;
      }
    }
    String sortKey(RowData e) =>
        e['date'] +
        (e['time'] == ''
            ? (e['slot'] == 'Noche' ? '20:00' : '12:00')
            : e['time']);
    return entries.values.toList()
      ..sort((a, b) => sortKey(a).compareTo(sortKey(b)));
  }

  List<RowData> songs(RowData e) => [
    for (final id in e['items'])
      if (records[id] != null) records[id]!,
  ];
  List<RowData> history(String id) =>
      all('event')
          .where(
            (r) =>
                r['slot'] != 'Ensayo' &&
                (r['status'] != 'Borrador' || r['confirmed'] == true) &&
                finished(r, now) &&
                performed(r).contains(id),
          )
          .toList()
        ..sort((a, b) => b['date'].compareTo(a['date']));
}

const verses = [
  ['Salmos 150:6', 'Todo lo que respira alabe a JAH. Aleluya.'],
  ['Salmos 100:2', 'Servid a Jehová con alegría. Venid ante él con regocijo.'],
  [
    'Salmos 96:1',
    'Cantad a Jehová canción nueva. Cantad a Jehová, toda la tierra.',
  ],
  ['Salmos 33:3', 'Cantadle cántico nuevo. Hacedlo bien, tañendo con júbilo.'],
  [
    'Salmos 95:1',
    'Venid, celebremos alegremente a Jehová. Cantemos con júbilo a la roca de nuestra salud.',
  ],
  [
    'Salmos 34:1',
    'Bendeciré a Jehová en todo tiempo. Su alabanza será siempre en mi boca.',
  ],
  [
    'Salmos 147:1',
    'Alabad a JAH, porque es bueno cantar salmos a nuestro Dios.',
  ],
  [
    'Salmos 149:1',
    'Cantad a Jehová canción nueva. Su alabanza sea en la congregación de los santos.',
  ],
];
RowData verse(DateTime d) {
  final v =
      verses[DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
          86400000 %
          verses.length];
  return db.records['verse-${dayKey(d)}'] ??
      {
        'id': 'verse-${dayKey(d)}',
        'kind': 'verse',
        'title': v[0],
        'body': v[1],
      };
}
