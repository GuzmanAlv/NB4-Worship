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
                Row(
                  children: [
                    if (videoId(r['original']) case final String vid) ...[
                      cover(vid, width: 88),
                      gap(12),
                    ],
                    Expanded(child: title(r['title'], 28)),
                  ],
                ),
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
                  LayoutBuilder(
                    builder: (c, b) {
                      final original = Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Tono original',
                            style: TextStyle(color: muted),
                          ),
                          SizedBox(
                            height: 48,
                            child: Center(child: title(r['key'], 23)),
                          ),
                        ],
                      );
                      final current = Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Tono actual',
                            style: TextStyle(color: muted),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Bajar semitono',
                                onPressed: () =>
                                    setState(() => n = (n - 1) % 12),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              SizedBox(
                                width: 54,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tone,
                                    key: const ValueKey('tonalidad'),
                                    style: TextStyle(
                                      fontSize: 25,
                                      fontWeight: FontWeight.bold,
                                      color: accent(c),
                                    ),
                                  ),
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
                      );
                      final reset = IconButton(
                        tooltip: 'Restablecer original',
                        onPressed: n == 0 ? null : () => setState(() => n = 0),
                        icon: const Icon(Icons.restart_alt),
                      );
                      final tools = Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilterChip(
                            selected: chords,
                            label: const Text('Acordes'),
                            onSelected: (v) => setState(() => chords = v),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Reducir letra',
                                onPressed: () => setState(
                                  () => size = (size - 2).clamp(12, 38),
                                ),
                                icon: const Icon(Icons.text_decrease),
                              ),
                              Text(
                                size.round().toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Ampliar letra',
                                onPressed: () => setState(
                                  () => size = (size + 2).clamp(12, 38),
                                ),
                                icon: const Icon(Icons.text_increase),
                              ),
                            ],
                          ),
                        ],
                      );
                      final tones =
                          b.maxWidth < 300 * MediaQuery.textScalerOf(c).scale(1)
                          ? Column(
                              children: [
                                original,
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [current, reset],
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: original),
                                const SizedBox(
                                  height: 46,
                                  child: VerticalDivider(),
                                ),
                                Expanded(flex: 2, child: current),
                                reset,
                              ],
                            );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [tones, const Divider(height: 24), tools],
                      );
                    },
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
                  runSpacing: 4,
                  children: [
                    for (int j = 0; j < 4; j++)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(
                          ['Letra', 'Estructura', 'Recursos', 'Información'][j],
                        ),
                        selected: tab == j,
                        onSelected: (_) {
                          if (tab == j) return;
                          setState(() => tab = j);
                          db.onTabChanged();
                        },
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
                else if (tab == 1)
                  songStructure(c, r, size)
                else if (tab == 2) ...[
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
  // The editor builds the preview before its Scaffold provides a Material style.
  final theme = Theme.of(c);
  final style = theme.textTheme.bodyLarge!.copyWith(
    inherit: false,
    color: theme.brightness == Brightness.dark
        ? Colors.white
        : theme.colorScheme.onSurface,
    decoration: TextDecoration.none,
    fontWeight: FontWeight.normal,
    fontSize: size,
    height: 1.35,
  );
  final cs = style.copyWith(
    fontSize: size * .87,
    height: 1.1,
    fontWeight: FontWeight.bold,
    color: accent(c),
  );
  final heading = RegExp(
    r'^\s*(?:\{([^}]+)\}|\[?((?:intro|coro|verso|puente|final|interludio|solo)\b(?:\s+\d+)?)\]?)\s*:?\s*(.*)$',
    caseSensitive: false,
  );
  final marker = RegExp(r'\[([^\]]+)\]');
  List<String>? instrumental(String s) {
    final tokens = chordLine(s.replaceAllMapped(marker, (m) => ' ${m[1]} '));
    return tokens?.map((entry) => entry.$2).toList();
  }

  // Recognize legacy transcriptions at display time without rewriting them.
  for (final line in normalizeScore(raw).split('\n')) {
    if (line.trim().isEmpty) {
      result.add(gap());
      continue;
    }
    final match = heading.firstMatch(line);
    final name = match?[1] ?? match?[2];
    final tail = match?[3] ?? line;
    final chords = instrumental(tail);
    if (name != null && (tail.isEmpty || chords != null)) {
      result.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            name.toUpperCase(),
            style: style.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              color: accent(c),
            ),
          ),
        ),
      );
      if (tail.isEmpty) continue;
    }
    if (chords != null) {
      if (show) {
        result.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: size,
              runSpacing: 8,
              children: [
                for (final chord in chords) Text(shift(chord, n), style: cs),
              ],
            ),
          ),
        );
      }
      continue;
    }
    final labels = <(int, String)>[];
    final lyric = StringBuffer();
    int last = 0;
    for (final m in marker.allMatches(line)) {
      lyric.write(line.substring(last, m.start));
      labels.add((lyric.length, shift(m[1]!, n)));
      last = m.end;
    }
    lyric.write(line.substring(last));
    final text = lyric.toString();
    if (!show || labels.isEmpty) {
      if (text.trim().isNotEmpty) result.add(Text(text, style: style));
      continue;
    }
    result.add(
      LayoutBuilder(
        builder: (c, b) {
          final scale = MediaQuery.textScalerOf(c);
          TextPainter measure(String text, TextStyle style, double width) =>
              TextPainter(
                text: TextSpan(text: text, style: style),
                textDirection: TextDirection.ltr,
                textScaler: scale,
              )..layout(maxWidth: width);
          // Keep each lyric line intact. Chords occupy a separate layer above it.
          final lines = <Widget>[];
          var start = 0;
          final full = '$text ';
          final layout = measure(full, style, b.maxWidth);
          for (final metric in layout.computeLineMetrics()) {
            final end = layout.getLineBoundary(TextPosition(offset: start)).end;
            final stop = end > start ? end : full.length;
            final fragment = full.substring(start, stop);
            final row = measure(fragment, style, double.infinity);
            final children = <Widget>[];
            final right = <double>[];
            double h = scale.scale(size) * 1.1;
            for (final (pos, chord) in labels) {
              if (pos < start || pos >= stop) continue;
              final label = measure(chord, cs, double.infinity);
              final w = label.width.ceilToDouble().clamp(1.0, b.maxWidth);
              h = label.height.ceilToDouble();
              label.dispose();
              final x = row
                  .getOffsetForCaret(
                    TextPosition(offset: pos - start),
                    Rect.zero,
                  )
                  .dx
                  .clamp(0.0, b.maxWidth - w);
              var lane = right.indexWhere((v) => v + 4 <= x);
              if (lane < 0) {
                lane = right.length;
                right.add(0);
              }
              right[lane] = x + w;
              children.add(
                Positioned(
                  left: x,
                  bottom: row.height + h * lane,
                  width: w,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(chord, style: cs),
                  ),
                ),
              );
            }
            if (fragment.trim().isNotEmpty || children.isNotEmpty) {
              lines.add(
                SizedBox(
                  width: b.maxWidth,
                  height: row.height + right.length * h + 5,
                  child: Stack(
                    children: [
                      ...children,
                      Positioned(
                        left: 0,
                        bottom: 0,
                        child: Text(fragment, style: style, softWrap: false),
                      ),
                    ],
                  ),
                ),
              );
            }
            row.dispose();
            start = stop;
            if (start >= full.length || metric.hardBreak) break;
          }
          layout.dispose();
          return Column(children: lines);
        },
      ),
    );
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: result);
}
