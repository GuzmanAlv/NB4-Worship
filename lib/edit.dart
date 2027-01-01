part of 'main.dart';

Widget input(
  String name,
  TextEditingController ctl, {
  int lines = 1,
  bool hidden = false,
  ValueChanged<String>? change,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: ctl,
    obscureText: hidden,
    onChanged: change,
    minLines: lines,
    maxLines: lines == 1 ? 1 : null,
    style: lines > 4 ? const TextStyle(fontFamily: 'monospace') : null,
    decoration: InputDecoration(labelText: name, alignLabelWithHint: true),
  ),
);
Widget pick(
  String label,
  String value,
  List<String> choices,
  ValueChanged<String> onChange,
) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: choices
        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
        .toList(),
    onChanged: (v) => onChange(v!),
  ),
);
Future<bool> confirm(String text) async =>
    await showDialog<bool>(
      context: nav.currentContext!,
      builder: (c) => AlertDialog(
        title: Text(text),
        actions: [
          TextButton(onPressed: pop, child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    ) ??
    false;
Future<void> removeRecord(RowData r) async {
  if (r['kind'] == 'song' &&
      db.all('event').any((e) => e['items'].contains(r['id']))) {
    say('Esta canción está en un repertorio. Retírala antes de eliminarla.');
    return;
  }
  if (await confirm('¿Eliminar ${r["title"]}?') &&
      (r['kind'] == 'event'
          ? await db.program([], [r])
          : await db.save([r], remove: true))) {
    pop();
  }
}

void editSong([RowData? old]) {
  final r = <String, dynamic>{
    'kind': 'song',
    'id': uid(),
    'key': 'C',
    'meter': '4/4',
    'state': 'Propuesta',
    'seconds': 240,
    'bpm': 90,
    'category': 'Adoración',
    ...?old,
  };
  final fields = {
    for (final k in [
      'title',
      'artist',
      'original',
      'source',
      'score',
      'links',
      'notes',
      'category',
      'bpm',
    ])
      k: TextEditingController(text: '${r[k] ?? ""}'),
    'duration': TextEditingController(text: duration(r['seconds'])),
  };
  final ctl = fields['score']!;
  final structure = StructureController(r);
  bool preview = false;
  String? measured, requested;
  int? seconds;
  String? videoMessage;

  bool loading = false, authorized = false;
  String? result;
  final scoreAnchor = GlobalKey();
  push(
    StatefulBuilder(
      builder: (c, set) {
        void report(String text) {
          if (c.mounted) set(() => result = text);
        }

        Future<void> insert(String text) async {
          if (!c.mounted) return;
          if (ctl.text.trim().isNotEmpty &&
              ctl.text != text &&
              !await confirm('¿Reemplazar la letra y los acordes actuales?')) {
            report('Se mantuvo la transcripción anterior.');
            return;
          }
          if (!c.mounted) return;
          ctl.text = text;
          set(() {
            preview = true;
            result =
                'Transcripción cargada. Revisa los acordes y el tono original antes de guardar.';
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final target = scoreAnchor.currentContext;
            if (target != null) {
              Scrollable.ensureVisible(
                target,
                duration: const Duration(milliseconds: 260),
              );
            }
          });
        }

        Future<void> pasteScore() async {
          try {
            final data = await Clipboard.getData(Clipboard.kTextPlain);
            await insert(readTranscription(data?.text ?? ''));
          } on FormatException catch (e) {
            report(e.message);
          } catch (_) {
            report('Pega el texto directamente en el campo Letra y acordes.');
          }
        }

        Future<void> complete() async {
          final link = fields['source']!.text.trim();
          final info = fromLink(link);
          if (info['title'] == null) {
            report('Usa el enlace de una canción de Cifra Club o LaCuerda.');
            return;
          }
          for (final k in ['title', 'artist']) {
            fields[k]!.text = info[k]!;
          }
          if (!authorized || !canReadScore(Uri.parse(link))) {
            report(
              'Título y artista completados. Puedes pegar una transcripción propia o autorizada.',
            );
            return;
          }
          set(() {
            loading = true;
            result = 'Buscando letra y acordes…';
          });
          try {
            final imported = await importScore(Uri.parse(link));
            if (fields['source']!.text.trim() == link && authorized) {
              await insert(imported);
            }
          } on FormatException catch (e) {
            report(
              '${e.message} Se conservaron el título y el artista. Puedes pegar el texto autorizado.',
            );
          } catch (_) {
            report(
              'No se pudo leer la transcripción. Puedes pegar el texto autorizado.',
            );
          } finally {
            if (c.mounted) set(() => loading = false);
          }
        }

        void moveChord(int direction) {
          final cursor = ctl.selection.baseOffset;
          final list = RegExp(r'\[[^\]]+\]').allMatches(ctl.text);
          final m = list
              .where((m) => m.start <= cursor && m.end >= cursor)
              .firstOrNull;
          if (m == null) {
            say('Coloca el cursor dentro del acorde entre corchetes.');
            return;
          }
          final bare = ctl.text.replaceRange(m.start, m.end, '');
          final at = m.start + direction;
          if (at < 0 ||
              at > bare.length ||
              '[]\n'.contains(bare[direction < 0 ? at : m.start])) {
            return;
          }
          ctl.text = bare.replaceRange(at, at, m[0]!);
          ctl.selection = TextSelection.collapsed(offset: at + 1);
        }

        return page(old == null ? 'Agregar canción' : 'Editar canción', [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              input(
                'Enlace de Cifra Club o LaCuerda',
                fields['source']!,
                change: (_) => set(() {
                  authorized = false;
                  result = null;
                }),
              ),
              if (canReadScore(
                Uri.tryParse(fields['source']!.text.trim()) ?? Uri(),
              ))
                CheckboxListTile(
                  value: authorized,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: loading ? null : (v) => set(() => authorized = v!),
                  title: const Text('Incluir letra y acordes'),
                  subtitle: const Text(
                    'Tengo permiso para importar y compartir esta transcripción con el ministerio.',
                  ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: loading ? null : complete,
                    icon: const Icon(Icons.link),
                    label: Text(
                      authorized
                          ? 'Importar canción'
                          : 'Completar título y artista',
                    ),
                  ),
                  if (fromLink(fields['source']!.text)['title'] != null)
                    TextButton.icon(
                      onPressed: () => openLink(fields['source']!.text.trim()),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Abrir fuente'),
                    ),
                  TextButton.icon(
                    onPressed: loading ? null : pasteScore,
                    icon: const Icon(Icons.content_paste),
                    label: const Text('Pegar letra y acordes'),
                  ),
                ],
              ),
              if (loading) const LinearProgressIndicator(),
              if (result != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(result!, semanticsLabel: result),
                ),
              gap(8),
              input('Título', fields['title']!),
              input('Artista', fields['artist']!),
              input('Categoría', fields['category']!),
              pick('Estado', r['state'], states, (v) => r['state'] = v),
              Row(
                children: [
                  Expanded(
                    child: pick('Tono original', r['key'], [
                      for (final k in {...keys, ...sharp}) ...[k, '${k}m'],
                    ], (v) => r['key'] = v),
                  ),
                  gap(),
                  Expanded(
                    child: pick('Compás', r['meter'], [
                      '2/4',
                      '3/4',
                      '4/4',
                      '6/8',
                      '12/8',
                    ], (v) => r['meter'] = v),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: input('BPM', fields['bpm']!)),
                  gap(),
                  Expanded(
                    child: input('Duración · m:ss', fields['duration']!),
                  ),
                ],
              ),
              SizedBox(key: scoreAnchor),
              section(
                'Letra y acordes',
                action: preview ? 'Editar' : 'Vista previa',
                onTap: () => set(() => preview = !preview),
              ),
              if (preview)
                score(c, normalizeScore(ctl.text), 0, 19, true)
              else ...[
                const Text(
                  'Pega acordes sobre la letra o escribe [G] junto a una sílaba. Usa {Coro} para secciones. Sitúa el cursor en un acorde para moverlo.',
                ),
                gap(),
                input('Transcripción propia o autorizada', ctl, lines: 7),
                Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Mover acorde a la izquierda',
                      onPressed: () => moveChord(-1),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    IconButton(
                      tooltip: 'Mover acorde a la derecha',
                      onPressed: () => moveChord(1),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                    TextButton(
                      onPressed: () => ctl.text = normalizeScore(ctl.text),
                      child: const Text('Reconocer acordes'),
                    ),
                  ],
                ),
              ],
              gap(),
              input(
                'YouTube o Spotify · original',
                fields['original']!,
                change: (value) async {
                  final id = videoId(value);
                  set(() {
                    requested = id;
                    measured = null;
                    seconds = null;
                    videoMessage = id == null ? null : 'Consultando duración…';
                  });
                  if (id == null) return;
                  final valueSeconds = await videoDuration(id);
                  if (!c.mounted || requested != id) return;
                  set(() {
                    measured = id;
                    seconds = valueSeconds;
                    if (seconds != null) {
                      fields['duration']!.text = duration(seconds!);
                    }
                    videoMessage = seconds == null
                        ? 'No se pudo comprobar la duración. Revísala manualmente.'
                        : 'Duración de YouTube · ${duration(seconds!)}';
                  });
                },
              ),
              if (videoId(fields['original']!.text) case final String vid)
                Row(
                  children: [
                    cover(vid, width: 90),
                    gap(10),
                    Expanded(child: Text(videoMessage ?? 'YouTube')),
                  ],
                ),
              input(
                'Otros enlaces · uno por línea',
                fields['links']!,
                lines: 2,
              ),
              section('Estructura'),
              const Text(
                'Escribe o pega el texto libremente. Toca el nombre de una sección debajo del texto para cambiar su color.',
              ),
              gap(8),
              structureEditor(structure),
              input('Notas musicales', fields['notes']!, lines: 2),
              FilledButton(
                onPressed: loading
                    ? null
                    : () async {
                        final v = fields.map(
                          (k, v) => MapEntry(k, v.text.trim()),
                        );
                        final bpm = int.tryParse(v['bpm']!);
                        final vid = videoId(v['original']);
                        if (vid != null &&
                            requested == vid &&
                            measured != vid) {
                          say('Espera a que se consulte la duración.');
                          return;
                        }
                        if (vid != null && measured != vid) {
                          set(() => loading = true);
                          final fetched = await videoDuration(vid);
                          if (!c.mounted) return;
                          set(() => loading = false);
                          if (vid != videoId(fields['original']!.text)) return;
                          measured = vid;
                          seconds = fetched;
                          if (fetched == null) {
                            say(
                              'Verifica la duración manualmente y vuelve a guardar.',
                            );
                            return;
                          }
                          fields['duration']!.text = duration(fetched);
                        }
                        final d = vid != null && seconds != null
                            ? duration(seconds!)
                            : v['duration']!;
                        v['duration'] = d;
                        if (v['title']!.isEmpty ||
                            v['artist']!.isEmpty ||
                            bpm == null ||
                            bpm < 30 ||
                            bpm > 240 ||
                            !RegExp(r'^\d{1,3}:[0-5]\d$').hasMatch(d)) {
                          say(
                            'Revisa título, artista, BPM (30–240) y duración (m:ss).',
                          );
                          return;
                        }
                        if ([
                          v['original']!,
                          v['source']!,
                          ...v['links']!.split('\n'),
                        ].any((s) => s.isNotEmpty && fromLink(s).isEmpty)) {
                          say(
                            'Los enlaces deben comenzar con https:// o http://',
                          );
                          return;
                        }
                        if (db
                            .all('song')
                            .any(
                              (x) =>
                                  x['id'] != r['id'] &&
                                  fold(x['title']) == fold(v['title']!) &&
                                  fold(x['artist']) == fold(v['artist']!),
                            )) {
                          say('Ya existe esa canción del mismo artista.');
                          return;
                        }
                        if (await db.save([
                          {
                            ...r,
                            ...v,
                            'structure': structure.text,
                            'structureColors': structure.colors,
                            'score': normalizeScore(v['score']!),
                            'seconds':
                                int.parse(d.split(':').first) * 60 +
                                int.parse(d.split(':').last),
                            'bpm': bpm,
                          },
                        ])) {
                          pop();
                        }
                      },
                child: const Text('Guardar canción'),
              ),
              if (old != null)
                TextButton(
                  onPressed: () => removeRecord(old),
                  child: const Text('Eliminar canción'),
                ),
            ],
          ),
        ]);
      },
    ),
  );
}

Future<String?> chooseDate(BuildContext c, String current) async {
  final d = await showDatePicker(
    context: c,
    initialDate: DateTime.parse(current),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  return d == null ? null : dayKey(d);
}

void schedule(DateTime d) {
  final count = DateTime(d.year, d.month + 1, 0).day;
  final days = db.agenda(DateTime(d.year, d.month), count);
  final selected = {for (final e in days) e['id']};
  final entries = [
    for (int i = 1; i <= count; i++)
      for (final slot in slots(DateTime(d.year, d.month, i).weekday))
        event(dayKey(DateTime(d.year, d.month, i)), slot),
  ];
  push(
    StatefulBuilder(
      builder: (c, set) => page('Programar ${months[d.month - 1]}', [
        const Text(
          'Los sábados son fijos. Los ensayos se crean al guardar. El martes y el domingo AM de la misma semana comparten repertorio.',
        ),
        for (final e in entries)
          CheckboxListTile(
            title: Text(pretty(e['date'])),
            subtitle: Text('${e["slot"]} · ${e["time"]}'),
            value: selected.contains(e['id']),
            onChanged: e['slot'] == 'Sábado'
                ? null
                : (v) => set(() {
                    if (v!) {
                      selected.add(e['id']);
                    } else {
                      selected.remove(e['id']);
                    }
                  }),
          ),
        FilledButton(
          onPressed: () async {
            final del = entries
                .where(
                  (e) =>
                      !selected.contains(e['id']) &&
                      db.records.containsKey(e['id']),
                )
                .toList();
            if (del.any((e) => db.records[e['id']]!['status'] != 'Pendiente')) {
              say(
                'Hay un repertorio vinculado. Conserva ese turno o elimina el evento desde la agenda.',
              );
              return;
            }
            final add = entries
                .where(
                  (e) =>
                      selected.contains(e['id']) &&
                      !db.records.containsKey(e['id']),
                )
                .toList();
            if (await db.program(add, del)) {
              pop();
              say('Agenda actualizada');
            }
          },
          child: const Text('Guardar programación'),
        ),
      ]),
    ),
  );
}

void newEvent({RowData? copy}) {
  editSet(
    event(today, 'Especial', id: uid(), title: copy?['title'] ?? 'Nuevo culto')
      ..addAll({'items': copy?['items'] ?? [], 'notes': copy?['notes'] ?? ''}),
    fresh: true,
  );
}

Widget dragSong(int index) => ReorderableDragStartListener(
  index: index,
  child: MouseRegion(
    cursor: SystemMouseCursors.grab,
    child: Tooltip(
      message: 'Arrastrar canción',
      child: SizedBox.square(
        dimension: 48,
        child: Builder(
          builder: (c) => Icon(Icons.drag_handle_rounded, color: accent(c)),
        ),
      ),
    ),
  ),
);

void reorderSet(RowData source) {
  if (!db.admin) return;
  final original = List<String>.from(source['items']);
  final ids = [...original];
  var saving = false;
  push(
    StatefulBuilder(
      builder: (c, set) => Scaffold(
        appBar: AppBar(title: const Text('Ordenar canciones')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, 14),
                    child: Text(
                      'Arrastra cada canción desde las dos líneas para cambiar su posición.',
                    ),
                  ),
                  Expanded(
                    child: AbsorbPointer(
                      absorbing: saving,
                      child: ReorderableListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        buildDefaultDragHandles: false,
                        itemCount: ids.length,
                        onReorderItem: (from, to) =>
                            set(() => ids.insert(to, ids.removeAt(from))),
                        itemBuilder: (_, i) {
                          final song = db.records[ids[i]];
                          return ListTile(
                            key: ValueKey(ids[i]),
                            contentPadding: const EdgeInsets.only(left: 8),
                            leading: Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: accent(c),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            minLeadingWidth: 24,
                            title: Text(song?['title'] ?? 'Sin canción'),
                            subtitle: Text(song?['artist'] ?? ''),
                            trailing: dragSong(i),
                          );
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final latest = db.records[source['id']];
                              if (!db.admin ||
                                  latest == null ||
                                  !listEquals(
                                    original,
                                    List<String>.from(latest['items']),
                                  )) {
                                say(
                                  'El repertorio cambió. Vuelve a abrirlo antes de ordenar.',
                                );
                                return;
                              }
                              if (listEquals(original, ids)) {
                                pop();
                                return;
                              }
                              set(() => saving = true);
                              final ok = await db.program([
                                {
                                  ...latest,
                                  'items': [...ids],
                                  if (latest['played'] != null)
                                    'played': ids
                                        .where(
                                          (id) => latest['played'].contains(id),
                                        )
                                        .toList(),
                                },
                              ]);
                              if (!c.mounted) return;
                              if (ok) {
                                Navigator.of(c).pop();
                                say('Orden guardado');
                              } else {
                                set(() => saving = false);
                              }
                            },
                      child: Text(saving ? 'Guardando…' : 'Guardar orden'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void editSet(RowData src, {bool fresh = false}) {
  final r = RowData.from(src);
  final done = !fresh && finished(r, now);
  final minutes = TextEditingController(text: eventMinutes(r).toString());
  final name = TextEditingController(text: r['title']),
      notes = TextEditingController(text: r['notes'] ?? ''),
      time = TextEditingController(text: r['time']);
  final ids = List<String>.from(r['items']),
      played = Set<String>.from(performed(r));
  String q = '';
  push(
    StatefulBuilder(
      builder: (c, set) {
        final songs = db
            .all('song')
            .where(
              (s) =>
                  !ids.contains(s['id']) &&
                  fold(
                    '${s["title"]} ${s["artist"]} ${s["state"]}',
                  ).contains(fold(q)),
            );
        return page('Preparar evento', [
          input('Nombre', name),
          if (r['linked'] == null &&
              (fresh || r['slot'] == 'Especial' || r['slot'] == 'Ensayo')) ...[
            line(pretty(r['date']), Icons.calendar_month, () async {
              final date = await chooseDate(c, r['date']);
              if (date != null) set(() => r['date'] = date);
            }),
            pick('Tipo', r['slot'], [
              'Especial',
              'Ensayo',
              'Culto',
              'Vigilia',
              'Reunión',
            ], (v) => set(() => r['slot'] = v)),
          ],
          input('Hora · HH:mm (opcional)', time),
          input('Duración del evento en minutos', minutes),
          const Text(
            'Al terminar se marcará como realizado. Sin hora, se cerrará al finalizar el día.',
          ),
          input('Lugar e indicaciones', notes, lines: 2),
          statusBadge(done ? 'Realizado' : publication({...r, 'items': ids})),
          if (!done && ids.isNotEmpty && r['status'] == 'Publicado')
            TextButton(
              onPressed: () => set(() => r['status'] = 'Borrador'),
              child: const Text('Volver a borrador'),
            ),
          if (!done && ids.isNotEmpty && r['status'] != 'Publicado')
            const Text(
              'Guarda los cambios y pulsa «Publicar repertorio» en la ficha.',
            ),
          if (sharedMonday(r) != null)
            const Text(
              'Martes y domingo por la mañana comparten las canciones y la publicación de esta semana.',
            ),
          title(total({...r, 'items': ids})),
          if (done) const Text('Marca solo las canciones interpretadas.'),
          if (ids.length > 1)
            const Text('Arrastra las dos líneas para ordenar las canciones.'),
          ReorderableListView.builder(
            buildDefaultDragHandles: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: ids.length,
            onReorderItem: (a, b) => set(() => ids.insert(b, ids.removeAt(a))),
            itemBuilder: (_, i) {
              final id = ids[i];
              return ListTile(
                key: ValueKey(id),
                contentPadding: EdgeInsets.zero,
                minLeadingWidth: 22,
                leading: done
                    ? Checkbox(
                        value: played.contains(id),
                        onChanged: (v) => set(() {
                          if (v!) {
                            played.add(id);
                          } else {
                            played.remove(id);
                          }
                        }),
                      )
                    : Text('${i + 1}'),
                title: Text(db.records[id]?['title'] ?? 'Sin canción'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Quitar del repertorio',
                      icon: const Icon(Icons.close),
                      onPressed: () => set(() => ids.removeAt(i)),
                    ),
                    if (ids.length > 1) dragSong(i),
                  ],
                ),
              );
            },
          ),
          gap(),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty ||
                  time.text.isNotEmpty &&
                      !RegExp(
                        r'^([01]\d|2[0-3]):[0-5]\d$',
                      ).hasMatch(time.text)) {
                say('Revisa el nombre y la hora (HH:mm).');
                return;
              }
              final length = int.tryParse(minutes.text.trim());
              if (length == null || length < 1 || length > 1440) {
                say('Indica una duración entre 1 y 1440 minutos.');
                return;
              }
              final update = {
                ...r,
                'title': name.text.trim(),
                'notes': notes.text,
                'time': time.text,
                'minutes': length,
                'items': ids,
              };
              update['status'] = publication(update);
              update.remove('played');
              update.remove('confirmed');
              if (done && finished(update, now)) {
                if (r['status'] != 'Borrador') update['status'] = 'Realizado';
                update['confirmed'] = true;
                update['played'] = ids.where(played.contains).toList();
              }
              if (await db.program([update])) {
                pop();
              }
            },
            child: const Text('Guardar cambios'),
          ),
          section('Agregar canciones'),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Buscar título, artista o estado',
            ),
            onChanged: (v) => set(() => q = v),
          ),
          for (final s in songs)
            line(
              s['title'],
              Icons.add_circle_outline,
              () => set(() {
                ids.add(s['id']);
                played.add(s['id']);
              }),
              sub: s['state'],
            ),
        ]);
      },
    ),
  );
}
