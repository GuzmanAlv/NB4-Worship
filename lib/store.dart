part of 'main.dart';

String uid() => DateTime.now().microsecondsSinceEpoch.toString();
DateTime get now => DateTime.now();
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
  'time': time,
  'items': [],
  'status': 'Pendiente',
};
List<RowData> sample() {
  final sat = now.add(Duration(days: (6 - now.weekday) % 7));
  final d = dayKey(sat);
  final songs = <RowData>[];
  const names = [
    'Un canto nuevo',
    'En tu presencia',
    'Luz del amanecer',
    'Nuestra esperanza',
    'Siempre fiel',
    'Una sola voz',
  ];
  const verses = [
    'Hoy levantamos nuestra voz|con alegría y gratitud',
    'En el silencio de este hogar|tu paz nos vuelve a reunir',
    'La noche ya se terminó|el cielo vuelve a florecer',
    'En medio de la tempestad|tu mano nos sostendrá',
    'Desde el inicio hasta el final|tu amor nos acompaña',
    'Distintos son nuestros caminos|un mismo canto nos unió',
  ];
  for (int i = 0; i < names.length; i++) {
    final v = verses[i].split('|');
    final n = [7, 2, 0, 5, 9, 3][i];
    final a = keys[n],
        b = keys[(n + 5) % 12],
        e = keys[(n + 7) % 12],
        m = '${keys[(n + 9) % 12]}m';
    songs.add({
      'id': 's$i',
      'kind': 'song',
      'title': names[i],
      'artist': 'NB4 · Ejemplo',
      'key': a,
      'bpm': [112, 72, 94, 68, 78, 104][i],
      'meter': '4/4',
      'seconds': [225, 264, 201, 277, 245, 213][i],
      'state': states[i < 4 ? 0 : i - 3],
      'category': i.isEven ? 'Alabanza' : 'Adoración',
      'score':
          '{Intro}\n[$a]    [$b]    [$m]    [$e]\n\n{Verso 1}\n[$a]${v[0]}\n[$b]${v[1]}\n[$m]Venimos juntos a [$e]cantar\n[$b]con todo el cora[$a]zón.\n\n{Coro}\n[$b]${names[i]}, [$a]Dios de amor,\n[$m]recibe nuestra adora[$e]ción.\n[$b]En cada nota y cada [$a]voz\n[$e]te damos nuestro [$a]amor.',
    });
  }
  return [
    ...songs,
    event(d, 'Sábado')..addAll({
      'status': 'Publicado',
      'items': ['s0', 's1', 's2', 's3', 's4'],
    }),
    event(dayKey(sat.subtract(const Duration(days: 7))), 'Sábado')..addAll({
      'status': 'Realizado',
      'items': ['s1', 's2'],
      'played': ['s1', 's2'],
    }),
    event(d, 'Ensayo', title: 'Ensayo general', time: '09:00'),
    {
      'id': 'notice',
      'kind': 'notice',
      'title': 'Antes del ensayo',
      'body':
          'Repasemos el coro de Un canto nuevo y la transición a En tu presencia.',
    },
    {
      'id': 'm',
      'kind': 'member',
      'title': 'Alex · Ejemplo',
      'body': 'Piano y voz',
    },
  ];
}

class Store extends ChangeNotifier {
  Map<String, RowData> records = {};
  String? user;
  String name = '';
  bool admin = false, offline = false;
  bool get demo => user == null;
  String get scope => user ?? 'demo';
  Timer? timer;
  RealtimeChannel? channel;
  List<RowData> all(String kind) => records.values
      .where((v) => v['kind'] == kind && (admin || v['status'] != 'Borrador'))
      .toList();
  void load() {
    timer?.cancel();
    if (channel != null) client.removeChannel(channel!);
    user = client.auth.currentUser?.id;
    offline = false;
    admin = demo && (prefs.getBool('demoAdmin') ?? true);
    name = client.auth.currentUser?.email?.split('@').first ?? 'Demo';
    final cache = prefs.getString('rows-$scope');
    final list = cache != null
        ? (jsonDecode(cache) as List).cast<RowData>()
        : demo
        ? sample()
        : <RowData>[];
    records = {for (final r in list) r['id']: r};
    if (!demo) {
      refresh();
      channel = client
          .channel('nb4-$scope')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'nb4_content',
            callback: (_) => refresh(),
          )
          .subscribe();
    }
    timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      notifyListeners();
      if (!demo && (offline || timer.tick % 15 == 0)) refresh();
    });
    notifyListeners();
  }

  void changed() => notifyListeners();
  Future<void> refresh() async {
    final id = user;
    if (id == null) return;
    try {
      final role = await client
          .from('nb4_access')
          .select('role')
          .eq('id', id)
          .maybeSingle();
      if (user != id) return;
      if (role == null) {
        admin = false;
        records.clear();
        offline = true;
        await prefs.remove('rows-$scope');
        say('Cuenta pendiente de habilitación.');
        notifyListeners();
        return;
      }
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
      if (user != id) return;
      admin = role['role'] == 'admin';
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
      if (user == id) offline = true;
    }
    notifyListeners();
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
      (r) => demo || saved.contains(r['id']) || r['kind'] == 'verse',
    );
    await prefs.setString('rows-$scope', jsonEncode(rows.toList()));
  }

  Future<bool> save(List<RowData> rows, {bool remove = false}) async {
    if (!admin &&
        rows.any((r) => r['kind'] != 'prayer' || r['owner'] != scope)) {
      say('Solo el administrador puede editar.');
      return false;
    }
    final session = scope;
    try {
      if (!demo && rows.isNotEmpty) {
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
              ),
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
                r['status'] == 'Realizado' &&
                (r['played'] ?? r['items']).contains(id),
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
