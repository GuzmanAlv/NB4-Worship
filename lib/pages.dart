part of 'main.dart';

String when(RowData e) =>
    '${pretty(e['date'])}${e['time'] == '' ? '' : ' · ${e["time"]}'}';
String total(RowData e) {
  final songs = db.songs(e);
  return '${songs.length} canciones  ·  ${duration(songs.fold<int>(0, (v, r) => v + r['seconds'] as int))} min';
}

Widget section(String name, {String? action, VoidCallback? onTap}) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 10),
  child: Row(
    children: [
      Expanded(child: title(name, 19)),
      if (action != null) TextButton(onPressed: onTap, child: Text(action)),
    ],
  ),
);
Widget cover(String id, {double width = 64}) => ClipRRect(
  borderRadius: BorderRadius.circular(9),
  child: Image.network(
    'https://i.ytimg.com/vi/$id/mqdefault.jpg',
    width: width,
    height: width * .65,
    fit: BoxFit.cover,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    errorBuilder: (_, _, _) => const Icon(Icons.music_note_rounded),
  ),
);
Widget songTile(BuildContext c, RowData r, {RowData? set, int? index}) {
  final i = states.indexOf(r['state']);
  final color = [
    green,
    const Color(0xffffba60),
    const Color(0xff90aaff),
  ][i < 0 ? 0 : i];
  return ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    leading: videoId(r['original']) != null
        ? cover(videoId(r['original'])!)
        : index != null
        ? Text(
            '${index + 1}'.padLeft(2, '0'),
            style: const TextStyle(color: muted, fontSize: 15),
          )
        : CircleAvatar(
            backgroundColor: color.withValues(alpha: .12),
            child: Icon(Icons.music_note_rounded, color: color),
          ),
    title: Text(
      index == null || videoId(r['original']) == null
          ? r['title']
          : '${index + 1}. ${r["title"]}',
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: Text(
      '${r["artist"]}  ·  ${r["bpm"]} BPM${index == null ? "  ·  ${r["state"]}" : ""}',
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          r['key'],
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: accent(c),
          ),
        ),
        gap(6),
        const Icon(Icons.chevron_right, size: 20, color: muted),
      ],
    ),
    onTap: () => push(
      SongView(
        r['id'],
        set == null
            ? [r['id']]
            : db.songs(set).map<String>((r) => r['id']).toList(),
      ),
    ),
  );
}

Widget statusBadge(String status) => Builder(
  builder: (c) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    final color = switch (status) {
      'Publicado' => dark ? green : const Color(0xff006342),
      'Borrador' => dark ? const Color(0xffffc565) : const Color(0xff854600),
      'Realizado' => dark ? const Color(0xff89c7ff) : const Color(0xff124e96),
      _ => dark ? const Color(0xffc2ccc8) : const Color(0xff41534c),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          status,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  },
);

Widget eventTile(RowData e) {
  final rehearsal = e['slot'] == 'Ensayo';
  final colors = rehearsal
      ? const [Color(0xff9666ef), Color(0xff6336bc)]
      : const [Color(0xff37efae), Color(0xff17b780)];
  final time = e['time'] as String;
  return Material(
    type: MaterialType.transparency,
    child: InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => setPage(e),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                rehearsal ? Icons.mic_rounded : Icons.church_rounded,
                semanticLabel: rehearsal ? 'Ensayo' : 'Culto',
                color: rehearsal ? Colors.white : const Color(0xff063f2f),
                size: 27,
              ),
            ),
            gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e['title'],
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  gap(3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      if (time.isNotEmpty)
                        Text(
                          time,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      Text(pretty(e['date'])),
                    ],
                  ),
                  gap(3),
                  statusBadge(eventStatus(e, now)),
                ],
              ),
            ),
            gap(4),
            const Icon(Icons.chevron_right_rounded, size: 20, color: muted),
          ],
        ),
      ),
    ),
  );
}

class Home extends StatelessWidget {
  final void Function(int) go;
  const Home(this.go, {super.key});
  @override
  Widget build(BuildContext c) {
    final at = now;
    final upcoming = db.upcoming(at, 90, at);
    final events = upcoming.where((e) => e['slot'] != 'Ensayo').toList();
    final e =
            events.firstOrNull ??
            event(
              dayKey(now.add(Duration(days: 91 + (6 - now.weekday) % 7))),
              'Sábado',
            ),
        songs = db.songs(e),
        v = verse(now);
    final notice = db.all('notice').lastOrNull;
    final hero = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        image: const DecorationImage(
          image: AssetImage('assets/branding/cover.png'),
          fit: BoxFit.cover,
          alignment: Alignment(.55, 0),
        ),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          height: 1.4,
          shadows: [Shadow(blurRadius: 6, color: Colors.black)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PRÓXIMO CULTO',
              style: TextStyle(
                color: green,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
                fontSize: 12,
              ),
            ),
            gap(9),
            title(e['title'], MediaQuery.sizeOf(c).width < 600 ? 29 : 38),
            Text(when(e)),
            gap(4),
            Text(songs.isEmpty ? 'Repertorio pendiente' : total(e)),
            gap(20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.black,
              ),
              onPressed: () => setPage(e),
              icon: const Icon(Icons.queue_music_rounded),
              label: Text(songs.isEmpty ? 'Ver culto' : 'Ver repertorio'),
            ),
          ],
        ),
      ),
    );
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        section('Repertorio', action: 'Ver listas', onTap: () => go(3)),
        box(
          c,
          Column(
            children: [
              if (songs.isEmpty)
                line(
                  'Por preparar',
                  Icons.music_note,
                  () => setPage(e),
                  sub: db.admin
                      ? 'Toca para elegir canciones'
                      : 'El líder aún no publicó la lista.',
                ),
              for (int i = 0; i < songs.length; i++)
                songTile(c, songs[i], index: i, set: e),
            ],
          ),
          padding: 10,
        ),
        if (notice != null) ...[
          section('Avisos', action: 'Ver todos', onTap: () => posts('notice')),
          box(
            c,
            line(
              notice['title'],
              Icons.campaign_outlined,
              () => posts('notice'),
              sub: notice['body'],
            ),
            padding: 8,
          ),
        ],
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        section('En la agenda', action: 'Ver mes', onTap: () => go(1)),
        box(
          c,
          Column(children: [for (final r in upcoming.take(5)) eventTile(r)]),
          padding: 8,
        ),
        section('Versículo del día'),
        box(
          c,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.format_quote_rounded, color: accent(c), size: 32),
              Text(
                v['body'],
                style: const TextStyle(
                  fontSize: 18,
                  height: 1.5,
                  fontStyle: FontStyle.italic,
                ),
              ),
              gap(),
              Text(
                v['title'],
                style: TextStyle(color: accent(c), fontWeight: FontWeight.bold),
              ),
              if ((v['notes'] ?? '') != '') Text(v['notes']),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (_, b) => ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          hero,
          if (b.maxWidth > 760)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: left),
                gap(24),
                Expanded(flex: 5, child: right),
              ],
            )
          else ...[
            left,
            right,
          ],
        ],
      ),
    );
  }
}

class Library extends StatefulWidget {
  final String initial;
  const Library({this.initial = 'Todas', super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  late String filter = widget.initial;
  String q = '';
  @override
  Widget build(BuildContext c) {
    final rows = db.all('song').where((r) {
      final h = db.history(r['id']);
      final bool ok = switch (filter) {
        'Todas' => true,
        'Favoritas' => db.flags('fav').contains(r['id']),
        'Descargadas' => db.flags('saved').contains(r['id']),
        'Interpretadas' => h.isNotEmpty,
        'Nunca tocadas' => h.isEmpty,
        _ => r['state'] == filter,
      };
      return ok &&
          fold(
            [
              'title',
              'artist',
              'category',
              'key',
              'bpm',
            ].map((k) => r[k]).join(' '),
          ).contains(fold(q));
    }).toList()..sort((a, b) => a['title'].compareTo(b['title']));
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Canción, artista, tono o BPM',
                ),
                onChanged: (v) => setState(() => q = v),
              ),
            ),
            if (db.admin)
              IconButton.filled(
                tooltip: 'Agregar canción',
                onPressed: () => editSong(),
                icon: const Icon(Icons.add),
              ),
          ],
        ),
        gap(8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in [
                'Todas',
                ...states,
                'Interpretadas',
                'Favoritas',
                'Descargadas',
                'Nunca tocadas',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: f == filter,
                    onSelected: (_) => setState(() => filter = f),
                  ),
                ),
            ],
          ),
        ),
        gap(),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('No hay canciones en esta selección.'))
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, i) => songTile(c, rows[i]),
                ),
        ),
      ],
    );
  }
}

class Agenda extends StatefulWidget {
  const Agenda({super.key});
  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> {
  DateTime? selected;
  bool weekly = false;
  @override
  Widget build(BuildContext c) {
    final at = now;
    final d = selected?.isAfter(at) == true ? selected! : at;
    final first = weekly
        ? DateTime(d.year, d.month, d.day - d.weekday + 1)
        : DateTime(d.year, d.month);
    final entries = db.upcoming(
      first,
      weekly ? 7 : DateTime(d.year, d.month + 1, 0).day,
      at,
    );
    void step(int n) => setState(
      () => selected = weekly
          ? d.add(Duration(days: n * 7))
          : DateTime(d.year, d.month + n),
    );
    return ListView(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: first.isAfter(at) ? () => step(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(
              child: title(
                weekly
                    ? pretty(dayKey(first))
                    : '${months[d.month - 1]} ${d.year}',
                19,
              ),
            ),
            IconButton(
              onPressed: () => step(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(
              label: Text(weekly ? 'Ver mes' : 'Ver semana'),
              onPressed: () => setState(() {
                weekly = !weekly;
                if (weekly && d.month == at.month && d.year == at.year) {
                  selected = null;
                }
              }),
            ),
            if (db.admin) ...[
              ActionChip(
                label: const Text('Programar mes'),
                onPressed: () => schedule(d),
              ),
              ActionChip(
                label: const Text('+ Evento'),
                onPressed: () => newEvent(),
              ),
            ],
          ],
        ),
        gap(),
        if (entries.isEmpty)
          box(
            c,
            Text(
              weekly
                  ? 'No quedan ensayos ni cultos esta semana.'
                  : 'No quedan ensayos ni cultos este mes.',
            ),
          ),
        for (final r in entries) ...[box(c, eventTile(r), padding: 8), gap(8)],
      ],
    );
  }
}

class Sets extends StatelessWidget {
  const Sets({super.key});
  @override
  Widget build(BuildContext c) {
    final rows =
        db
            .all('event')
            .where(
              (r) =>
                  (r['items'] as List).isNotEmpty &&
                  (r['linked'] == null || (db.admin && finished(r, now))),
            )
            .toList()
          ..sort((a, b) => b['date'].compareTo(a['date']));
    return ListView(
      children: [
        if (db.admin)
          FilledButton.icon(
            onPressed: () => newEvent(),
            icon: const Icon(Icons.add),
            label: const Text('Crear repertorio'),
          ),
        gap(),
        if (rows.isEmpty) const Text('Aún no hay repertorios.'),
        for (final r in rows) ...[box(c, eventTile(r), padding: 10), gap()],
      ],
    );
  }
}

void setPage(RowData initial) => push(
  reactive((c) {
    final e = db.records[initial['id']] ?? initial;
    if (!db.admin && e['status'] == 'Borrador') {
      return page('Repertorio', [const Text('Pendiente de publicación')]);
    }
    final list = db.songs(e);
    final done = finished(e, now);
    final source = db.records[e['linked']] ?? e;
    return page(e['title'], [
      Text(when(e)),
      gap(),
      statusBadge(eventStatus(e, now)),
      if (done && e['status'] == 'Borrador')
        const Text('Borrador privado · No se publicó este repertorio.'),
      if (e['time'] != '')
        Text(
          'Fin previsto · ${eventEnd(e).toIso8601String().substring(11, 16)}',
        ),
      Text(total(e)),
      gap(),
      if ((e['notes'] ?? '') != '') Text(e['notes']),
      if (list.isNotEmpty)
        Wrap(
          spacing: 8,
          children: [
            if (db.admin && !done && list.length > 1)
              ActionChip(
                avatar: const Icon(Icons.reorder_rounded),
                label: const Text('Ordenar canciones'),
                onPressed: () => reorderSet(db.records[e['linked']] ?? e),
              ),
            ActionChip(
              avatar: const Icon(Icons.download_outlined),
              label: const Text('Descargar'),
              onPressed: () async {
                for (final r in [e, ...list]) {
                  if (!db.flags('saved').contains(r['id'])) {
                    await db.toggle('saved', r['id']);
                  }
                }
                say('Repertorio guardado en este dispositivo');
              },
            ),
            if (e['status'] != 'Borrador')
              ActionChip(
                label: const Text('WhatsApp'),
                onPressed: () => openLink(
                  'https://wa.me/?text=${Uri.encodeComponent([e["title"], when(e), ...list.map((r) => r["title"])].join("\n"))}',
                ),
              ),
          ],
        ),
      for (int i = 0; i < list.length; i++)
        songTile(c, list[i], index: i, set: e),
      gap(),
      if (db.admin) ...[
        if (!done && publication(source) == 'Borrador')
          FilledButton.icon(
            icon: const Icon(Icons.publish_rounded),
            label: const Text('Publicar repertorio'),
            onPressed: () async {
              if (await db.program([
                {...source, 'status': 'Publicado'},
              ])) {
                say('Repertorio publicado');
              }
            },
          ),
        FilledButton(
          onPressed: () => editSet(done ? e : source),
          child: Text(
            done ? 'Corregir canciones interpretadas' : 'Editar repertorio',
          ),
        ),
        TextButton(
          onPressed: () => newEvent(copy: e),
          child: const Text('Duplicar para otra fecha'),
        ),
        if (e['linked'] != null && !done) ...[
          TextButton(
            onPressed: () => changePracticeDuration(c, e),
            child: const Text('Duración del ensayo'),
          ),
          TextButton(
            onPressed: () => reschedule(c, e),
            child: const Text('Reprogramar ensayo'),
          ),
        ],
        if (e['linked'] == null && e['slot'] != 'Sábado')
          TextButton(
            onPressed: () => removeRecord(e),
            child: const Text('Eliminar evento'),
          ),
      ],
    ]);
  }),
);
Future<void> openLink(String url) async {
  try {
    if (fromLink(url).isNotEmpty &&
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}
  say('No se pudo abrir el enlace.');
}

const names = {
  'member': 'Integrantes',
  'notice': 'Avisos',
  'prayer': 'Peticiones de oración',
  'verse': 'Versículos',
  'faith': 'Devocionales y formación',
};
void posts(String kind) => push(
  reactive((c) {
    final rows = db.all(kind)..sort((a, b) => b['id'].compareTo(a['id']));
    return page(names[kind]!, [
      if (kind == 'verse') ...[
        title(verse(now)['title']),
        Text(verse(now)['body']),
        section('Selecciones del administrador'),
      ],
      if (db.admin || kind == 'prayer')
        FilledButton.icon(
          onPressed: () => editPost(kind),
          icon: const Icon(Icons.add),
          label: Text(kind == 'verse' ? 'Programar versículo' : 'Agregar'),
        ),
      gap(),
      if (rows.isEmpty) const Text('Todavía no hay registros.'),
      for (final r in rows) ...[
        box(
          c,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kind == 'verse') Text(pretty(r['date'])),
              title(r['title'], 17),
              gap(6),
              Text(r['body']),
              if ((r['notes'] ?? '') != '') Text(r['notes']),
              if (db.admin || kind == 'prayer' && r['owner'] == db.scope)
                TextButton(
                  onPressed: () => editPost(kind, r),
                  child: const Text('Editar'),
                ),
            ],
          ),
        ),
        gap(),
      ],
    ]);
  }),
);
void editPost(String kind, [RowData? old]) {
  final a = TextEditingController(text: old?['title']),
      b = TextEditingController(text: old?['body']),
      n = TextEditingController(text: old?['notes']);
  String date = old?['date'] ?? today;
  push(
    StatefulBuilder(
      builder: (c, set) => page(names[kind]!, [
        if (kind == 'verse' && old == null)
          line(pretty(date), Icons.calendar_today, () async {
            final v = await chooseDate(c, date);
            if (v != null) set(() => date = v);
          }),
        input(
          kind == 'member'
              ? 'Nombre'
              : kind == 'verse'
              ? 'Referencia bíblica'
              : 'Título',
          a,
        ),
        input(
          kind == 'member' ? 'Instrumentos o voz' : 'Texto',
          b,
          lines: kind == 'member' ? 1 : 4,
        ),
        if (kind == 'verse') input('Reflexión opcional', n, lines: 2),
        if (kind == 'prayer')
          const Text('Esta petición será visible para todo el ministerio.'),
        FilledButton(
          onPressed: () async {
            if (a.text.trim().isEmpty || b.text.trim().isEmpty) {
              say('Completa los campos.');
              return;
            }
            if (await db.save([
              {
                'id': kind == 'verse' ? 'verse-$date' : old?['id'] ?? uid(),
                'kind': kind,
                if (kind != 'prayer') 'date': date,
                'title': a.text,
                'body': b.text,
                if (kind != 'prayer') 'notes': n.text,
                'owner': old?['owner'] ?? db.scope,
              },
            ])) {
              pop();
            }
          },
          child: const Text('Guardar'),
        ),
        if (old != null)
          TextButton(
            onPressed: () => removeRecord(old),
            child: Text(kind == 'verse' ? 'Volver al automático' : 'Eliminar'),
          ),
      ]),
    ),
  );
}

Widget more(BuildContext c) => ListView(
  children: [
    line(
      'Mi cuenta',
      Icons.account_circle_outlined,
      accountPage,
      sub: db.guest
          ? 'Acceso público'
          : db.admin
          ? 'Administrador'
          : 'Integrante',
    ),
    for (final kind in [if (!db.guest) 'member', 'notice'])
      line(
        names[kind]!,
        kind == 'member' ? Icons.people_alt_outlined : Icons.campaign_outlined,
        () => posts(kind),
      ),
    line(
      'Estadísticas musicales',
      Icons.bar_chart,
      () => push(
        reactive((c) {
          final songs = db.all('song')
            ..sort(
              (a, b) => db
                  .history(b['id'])
                  .length
                  .compareTo(db.history(a['id']).length),
            );
          return page('Estadísticas', [
            title('${songs.length} canciones'),
            for (final s in states)
              Text('$s · ${songs.where((r) => r["state"] == s).length}'),
            gap(),
            for (final s in songs)
              line(
                s['title'],
                Icons.music_note,
                () => push(SongView(s['id'], [s['id']])),
                sub: db.history(s['id']).isEmpty
                    ? 'Nunca interpretada'
                    : '${db.history(s["id"]).length} veces · ${pretty(db.history(s["id"]).first["date"])}',
              ),
          ]);
        }),
      ),
    ),
    for (final f in ['Favoritas', 'Descargadas'])
      line(
        f,
        f == 'Favoritas' ? Icons.favorite_border : Icons.download,
        () => push(
          Scaffold(
            appBar: AppBar(title: title(f)),
            body: reactive(
              (_) => Padding(
                padding: const EdgeInsets.all(16),
                child: Library(initial: f),
              ),
            ),
          ),
        ),
      ),
    section('Área espiritual'),
    for (final k in ['verse', 'faith', if (!db.guest) 'prayer'])
      line(names[k]!, Icons.menu_book_outlined, () => posts(k)),
    section('Preferencias'),
    SwitchListTile(
      title: const Text('Modo claro'),
      value: prefs.getBool('light') ?? false,
      onChanged: (v) async {
        await prefs.setBool('light', v);
        db.changed();
      },
    ),
    SwitchListTile(
      title: const Text('Mostrar acordes al abrir'),
      value: prefs.getBool('chords') ?? true,
      onChanged: (v) async {
        await prefs.setBool('chords', v);
        db.changed();
      },
    ),
    SwitchListTile(
      title: const Text('Recordatorios'),
      subtitle: const Text(
        'Dos horas antes de cada ensayo y culto. En iPhone, abre la web desde la pantalla de inicio.',
      ),
      value: prefs.getBool('reminders') ?? false,
      onChanged: (enabled) async {
        final result = await reminders(enabled);
        if (result == 'ok') {
          await prefs.setBool('reminders', enabled);
          db.changed();
          say(
            enabled ? 'Recordatorios activados' : 'Recordatorios desactivados',
          );
        } else {
          say(result);
        }
      },
    ),
    line(
      'Probar notificación',
      Icons.notifications_active_outlined,
      () async {
        final result = await testNotification();
        say(
          result == 'ok'
              ? 'Prueba enviada. Revisa las notificaciones de este dispositivo.'
              : result,
        );
      },
      sub: 'Solo en este dispositivo. No cambia tus recordatorios.',
    ),
    line('Sincronizar ahora', Icons.sync, db.refresh),
    gap(50),
  ],
);
void accountPage() {
  final email = TextEditingController(), pass = TextEditingController();
  bool busy = false;
  push(
    StatefulBuilder(
      builder: (c, set) => reactive(
        (c) => page('Mi cuenta', [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset('assets/branding/nb4_worship.png', width: 180),
            ),
          ),
          gap(),
          if (db.guest) ...[
            title('Acceso al ministerio'),
            gap(),
            input('Correo electrónico', email),
            input('Contraseña', pass, hidden: true),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      set(() => busy = true);
                      try {
                        await client.auth.signInWithPassword(
                          email: email.text.trim(),
                          password: pass.text,
                        );
                        db.load();
                        nav.currentState!.popUntil((r) => r.isFirst);
                      } catch (_) {
                        if (c.mounted) set(() => busy = false);
                        say(
                          'No se pudo iniciar sesión. Revisa el acceso y la conexión.',
                        );
                      }
                    },
              child: Text(busy ? 'Conectando…' : 'Iniciar sesión'),
            ),
          ] else ...[
            title(db.name),
            Text(db.admin ? 'Administrador' : 'Integrante'),
            gap(),
            FilledButton(
              onPressed: () async {
                await prefs.remove('rows-${db.scope}');
                await client.auth.signOut(scope: SignOutScope.local);
                db.load();
                nav.currentState!.popUntil((r) => r.isFirst);
              },
              child: const Text('Cerrar sesión'),
            ),
          ],
        ]),
      ),
    ),
  );
}
