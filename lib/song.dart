part of 'main.dart';

class SongView extends StatefulWidget {
  final String id;
  final List<String> order;
  const SongView(this.id, this.order, {super.key});
  @override
  State<SongView> createState() => _SongViewState();
}

class _SongViewState extends State<SongView> {
  late String id = widget.id;
  int n = 0, tab = 0;
  bool chords = prefs.getBool('chords') ?? true;
  double size = prefs.getDouble('size') ?? 19;
  void move(int pos) => setState(() {
    id = widget.order[pos];
    n = 0;
    tab = 0;
  });
  @override
  Widget build(BuildContext context) => reactive((c) {
    final r = db.records[id];
    if (r == null) {
      return page('Canción', [const Text('Canción no disponible')]);
    }
    final fav = db.flags('fav').contains(id),
        saved = db.flags('saved').contains(id);
    final i = widget.order.indexOf(id), count = widget.order.length;
    final h = db.history(id);
    final tone = shift(r['key'], n);
    final links = [
      for (final k in ['original', 'source', 'links'])
        ...(r[k] ?? '')
            .toString()
            .split('\n')
            .where((s) => s.trim().isNotEmpty),
    ];
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Favorita',
            onPressed: () => db.toggle('fav', id),
            icon: Icon(
              fav ? Icons.favorite : Icons.favorite_border,
              color: fav ? accent(c) : null,
            ),
          ),
          IconButton(
            tooltip: saved ? 'Quitar descarga' : 'Descargar',
            onPressed: () async {
              await db.toggle('saved', id);
              say(
                saved ? 'Descarga eliminada' : 'Canción guardada sin conexión',
              );
            },
            icon: Icon(saved ? Icons.offline_pin : Icons.download_outlined),
          ),
          if (db.admin)
            IconButton(
              tooltip: 'Editar canción',
              onPressed: () => editSong(r),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      bottomNavigationBar: count < 2
          ? null
          : SafeArea(
              child: Wrap(
                alignment: WrapAlignment.spaceAround,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: i == 0 ? null : () => move(i - 1),
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Anterior'),
                  ),
                  Text('${i + 1} / $count'),
                  TextButton.icon(
                    onPressed: i == count - 1 ? null : () => move(i + 1),
                    icon: const Icon(Icons.chevron_right),
                    label: const Text('Siguiente'),
                  ),
                ],
              ),
            ),
      body: GestureDetector(
        onHorizontalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0).abs() > 350) {
            move((i + (d.primaryVelocity! < 0 ? 1 : -1)).clamp(0, count - 1));
          }
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              key: ValueKey(id),
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 60),
              children: [
                title(r['title'], 28),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text('${r["artist"]}  ·  ${duration(r["seconds"])}'),
                    Text(
                      '${r["bpm"]} BPM',
                      style: TextStyle(
                        color: accent(c),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                gap(),
                box(
                  c,
                  Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            children: [
                              const Text('Tono original'),
                              title(r['key'], 22),
                            ],
                          ),
                          Column(
                            children: [
                              const Text('Tono actual'),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Bajar semitono',
                                    onPressed: () =>
                                        setState(() => n = (n - 1) % 12),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  Text(
                                    tone,
                                    style: TextStyle(
                                      color: accent(c),
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Subir semitono',
                                    onPressed: () =>
                                        setState(() => n = (n + 1) % 12),
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Restablecer original',
                            onPressed: () => setState(() => n = 0),
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                      const Divider(),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          FilterChip(
                            selected: chords,
                            label: const Text('Acordes'),
                            onSelected: (v) => setState(() => chords = v),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => size = (size - 2).clamp(12, 38)),
                            icon: const Icon(Icons.text_decrease),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => size = (size + 2).clamp(12, 38)),
                            icon: const Icon(Icons.text_increase),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                gap(),
                if ((r['original'] ?? '') != '')
                  TextButton.icon(
                    onPressed: () => openLink(r['original']),
                    icon: const Icon(Icons.play_circle),
                    label: const Text('Escuchar original'),
                  ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (int j = 0; j < 3; j++)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(['Letra', 'Recursos', 'Información'][j]),
                        selected: tab == j,
                        onSelected: (_) => setState(() => tab = j),
                      ),
                  ],
                ),
                gap(),
                if (tab == 0 &&
                    (r['score'] ?? '').toString().trim().isEmpty) ...[
                  const Text(
                    'Esta canción aún no tiene letra ni acordes guardados.',
                  ),
                  if (fromLink(r['source'] ?? '').isNotEmpty)
                    TextButton.icon(
                      onPressed: () => openLink(r['source']),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Consultar en la fuente'),
                    ),
                ] else if (tab == 0)
                  score(c, r['score'], n, size, chords)
                else if (tab == 1) ...[
                  if (links.isEmpty) const Text('Aún no se agregaron enlaces.'),
                  for (final link in links)
                    line(
                      link == r['original']
                          ? 'Canción original'
                          : Uri.tryParse(link)?.host ?? 'Enlace',
                      Icons.open_in_new,
                      () => openLink(link),
                      sub: link,
                    ),
                ] else ...[
                  title(r['state']),
                  Text(r['category']),
                  Text(r['notes'] ?? ''),
                  section('Interpretaciones · ${h.length}'),
                  for (final e in h) eventTile(e),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  });
}

Widget score(BuildContext c, String raw, int n, double size, bool show) {
  final result = <Widget>[];
  for (final line in raw.split('\n')) {
    if (line.trim().isEmpty) {
      result.add(gap());
      continue;
    }
    if ((line.startsWith('{') && line.endsWith('}')) ||
        RegExp(r'^(INTRO|CORO|VERSO|PUENTE|FINAL)\b').hasMatch(line)) {
      result.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            line.replaceAll(RegExp('[{}]'), '').toUpperCase(),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              color: accent(c),
            ),
          ),
        ),
      );
      continue;
    }
    final words = <InlineSpan>[];
    final parts = RegExp(r'(?:\[([^\]]+)\])?([^\[]*)').allMatches(line);
    for (final p in parts) {
      if (p[0]!.isEmpty) continue;
      final lyric = p[2]!;
      if (!show || p[1] == null) {
        words.add(TextSpan(text: lyric));
        continue;
      }
      final first = RegExp(r'^\s*\S*\s*').firstMatch(lyric)![0]!;
      words.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.bottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${shift(p[1]!, n)} ',
                style: TextStyle(
                  color: accent(c),
                  fontSize: size * .87,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(first, style: TextStyle(fontSize: size, height: 1.45)),
            ],
          ),
        ),
      );
      words.add(TextSpan(text: lyric.substring(first.length)));
    }
    result.add(
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(children: words),
          style: TextStyle(fontSize: size, height: 1.45),
        ),
      ),
    );
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: result);
}
