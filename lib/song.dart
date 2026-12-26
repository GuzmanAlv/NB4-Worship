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
                Text('${r["artist"]}  ·  ${duration(r["seconds"])}'),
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
                      Beat(r, key: ValueKey('$id-${r["bpm"]}-${r["meter"]}')),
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
                if (tab == 0)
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

class Beat extends StatefulWidget {
  final RowData r;
  const Beat(this.r, {super.key});
  @override
  State<Beat> createState() => _BeatState();
}

class _BeatState extends State<Beat> {
  late int bpm = widget.r['bpm'],
      meter = int.parse(widget.r['meter'].split('/').first);
  final players = [AudioPlayer(), AudioPlayer()];
  Timer? timer;
  int step = -1;
  DateTime? last;
  double volume = .6;
  @override
  void initState() {
    super.initState();
    for (final p in players) {
      p.setReleaseMode(ReleaseMode.stop);
    }
  }

  void tick() {
    if (!mounted) return;
    setState(() => step = (step + 1) % meter);
    players[step == 0 ? 0 : 1]
        .play(
          AssetSource('audio/${step == 0 ? 1320 : 880}.wav'),
          volume: volume,
        )
        .catchError((Object error) {
          stop();
          say('El navegador no permitió reproducir el sonido.');
        });
  }

  void start() {
    timer?.cancel();
    step = -1;
    timer = Timer.periodic(
      Duration(microseconds: 60000000 ~/ bpm),
      (_) => tick(),
    );
    tick();
  }

  void stop() {
    timer?.cancel();
    timer = null;
    if (mounted) setState(() => step = -1);
  }

  void tempo(int b) {
    setState(() => bpm = b.clamp(30, 240));
    if (timer != null) start();
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final p in players) {
      p.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Column(
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconButton.filled(
            tooltip: timer == null ? 'Iniciar metrónomo' : 'Detener metrónomo',
            onPressed: timer == null ? start : stop,
            icon: Icon(timer == null ? Icons.play_arrow : Icons.stop),
          ),
          IconButton(
            onPressed: () => tempo(bpm - 1),
            icon: const Icon(Icons.remove),
          ),
          Text('$bpm BPM'),
          IconButton(
            onPressed: () => tempo(bpm + 1),
            icon: const Icon(Icons.add),
          ),
          TextButton(
            onPressed: () {
              final t = now;
              final ms = t.difference(last ?? t).inMilliseconds;
              if (ms >= 250 && ms <= 2000) tempo((60000 / ms).round());
              last = t;
            },
            child: const Text('Tap'),
          ),
        ],
      ),
      Row(
        children: [
          DropdownButton<int>(
            value: meter,
            items: [
              for (final i in [2, 3, 4, 6, 12])
                DropdownMenuItem(value: i, child: Text('$i/${i > 4 ? 8 : 4}')),
            ],
            onChanged: (v) => setState(() => meter = v!),
          ),
          gap(8),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (int i = 0; i < meter; i++)
                  Expanded(
                    child: Container(
                      height: 7,
                      margin: const EdgeInsets.all(1),
                      color: step == i
                          ? accent(c)
                          : muted.withValues(alpha: .3),
                    ),
                  ),
              ],
            ),
          ),
          gap(6),
          const Icon(Icons.volume_down, size: 18),
          Expanded(
            child: Slider(
              value: volume,
              onChanged: (v) => setState(() => volume = v),
            ),
          ),
        ],
      ),
    ],
  );
}
