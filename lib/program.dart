part of 'main.dart';

int eventMinutes(RowData e) => e['minutes'] as int? ?? 90;

DateTime eventEnd(RowData e) {
  final date = DateTime.parse(e['date']);
  final time = (e['time'] ?? '').toString().split(':');
  if (time.length != 2) return DateTime(date.year, date.month, date.day + 1);
  return DateTime(
    date.year,
    date.month,
    date.day,
    int.parse(time.first),
    int.parse(time.last) + eventMinutes(e),
  );
}

// Completion follows the church clock, independently of draft visibility.
bool finished(RowData e, DateTime at) =>
    e['status'] == 'Realizado' || !at.isBefore(eventEnd(e));

String publication(RowData e) {
  if ((e['items'] as List).isEmpty) return 'Pendiente';
  return e['status'] == 'Publicado' || e['status'] == 'Realizado'
      ? 'Publicado'
      : 'Borrador';
}

String eventStatus(RowData e, DateTime at) =>
    finished(e, at) ? 'Realizado' : publication(e);

List performed(RowData e) =>
    (e['status'] == 'Realizado' || e['confirmed'] == true) &&
        e['played'] != null
    ? e['played']
    : e['items'];

String slotTime(String date, String slot) => switch (slot) {
  'Sábado' => '20:00',
  'Mañana' => '09:00',
  'Noche' => DateTime.parse(date).weekday == 7 ? '19:30' : '20:00',
  _ => '',
};

String? sharedMonday(RowData e) {
  final d = DateTime.parse(e['date']);
  if (!(d.weekday == 2 && e['slot'] == 'Noche' ||
      d.weekday == 7 && e['slot'] == 'Mañana')) {
    return null;
  }
  return dayKey(DateTime(d.year, d.month, d.day - d.weekday + 1));
}

List<RowData> practices(RowData e) {
  final d = DateTime.parse(e['date']);
  RowData make(int before, String hour, String label) {
    final day = dayKey(DateTime(d.year, d.month, d.day - before));
    return event(
      day,
      'Ensayo',
      id: 'practice:$day:$hour',
      title: 'Ensayo · $label',
      time: hour,
    )..addAll({
      'linked': e['id'],
      'items': e['items'],
      'status': publication(e),
    });
  }

  if (e['slot'] == 'Sábado') {
    return [make(3, '20:30', 'sábado'), make(0, '18:30', 'sábado')];
  }
  if (sharedMonday(e) != null) {
    return [
      make(d.weekday - 1, '20:30', d.weekday == 2 ? 'martes' : 'domingo AM'),
    ];
  }
  if (d.weekday == 7 && e['slot'] == 'Noche') {
    return [make(2, '20:30', 'domingo PM'), make(0, '18:00', 'domingo PM')];
  }
  return [];
}

// Include services outside the edited month when rebuilding shared rehearsals.
({List<RowData> put, List<RowData> drop}) plan(
  Map<String, RowData> records,
  List<RowData> edits,
  List<RowData> deleted, {
  DateTime? at,
}) {
  final put = <String, RowData>{
    for (final e in edits)
      e['id']: {...e, if (e['status'] != 'Realizado') 'status': publication(e)},
  };
  final drop = <String, RowData>{for (final e in deleted) e['id']: e};
  final services = {...records, ...put}
    ..removeWhere(
      (k, v) =>
          drop.containsKey(k) || v['kind'] != 'event' || v['linked'] != null,
    );
  final affected = <String>{};
  for (final e in [...put.values, ...deleted]) {
    if (at != null &&
        records.containsKey(e['id']) &&
        finished(records[e['id']]!, at) &&
        !drop.containsKey(e['id']) &&
        finished(e, at)) {
      continue;
    }
    affected.addAll(practices(e).map<String>((p) => p['id']));
    final monday = sharedMonday(e);
    if (monday == null || drop.containsKey(e['id'])) continue;
    for (final other in services.values.toList()) {
      if (other['id'] == e['id'] || sharedMonday(other) != monday) continue;
      final copyExisting =
          !records.containsKey(e['id']) && e['status'] == 'Pendiente';
      final source = copyExisting ? other : e,
          target = copyExisting ? e : other;
      if (target['status'] == 'Realizado' ||
          (at != null && finished(target, at))) {
        continue;
      }
      final row = {
        ...target,
        'items': source['items'],
        'status': publication(source),
      };
      put[row['id']] = services[row['id']] = row;
    }
  }
  final generated = <String, RowData>{};
  for (final e in services.values) {
    for (final p in practices(e)) {
      final id = p['id'] as String;
      if (!affected.contains(id)) continue;
      if (generated.containsKey(id)) {
        p['title'] = 'Ensayo · martes y domingo AM';
        if (e['status'] == 'Realizado') {
          generated[id]!['title'] = p['title'];
          continue;
        }
      }
      final prior = records[id];
      if (prior != null && at != null && finished(prior, at)) {
        generated[id] = {...prior};
        continue;
      }
      if (prior?['minutes'] != null) p['minutes'] = prior!['minutes'];
      if (prior != null && prior['customTime'] == true) {
        p.addAll({
          'date': prior['date'],
          'time': prior['time'],
          'customTime': true,
        });
      }
      generated[id] = p;
    }
  }
  put.addAll(generated);
  for (final id in affected) {
    if (!generated.containsKey(id) && records[id] != null) {
      drop[id] = records[id]!;
    }
  }
  return (put: put.values.toList(), drop: drop.values.toList());
}

Future<void> changePracticeDuration(BuildContext c, RowData e) async {
  final controller = TextEditingController(text: eventMinutes(e).toString());
  final length = await showDialog<int>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const Text('Duración del ensayo'),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Minutos · 1 a 1440'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(ctx, int.tryParse(controller.text.trim()) ?? 0),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
  if (length == null) return;
  if (length < 1 || length > 1440) {
    say('Indica una duración entre 1 y 1440 minutos.');
    return;
  }
  final current = db.records[e['id']];
  if (current != null && db.admin) {
    await db.save([
      {...current, 'minutes': length},
    ]);
  }
}

Future<void> reschedule(BuildContext c, RowData e) async {
  final day = await chooseDate(c, e['date']);
  if (day == null || !c.mounted) return;
  final t = await showTimePicker(
    context: c,
    initialTime: TimeOfDay.fromDateTime(DateTime.parse('${day}T${e["time"]}')),
  );
  if (t != null) {
    await db.save([
      {
        ...e,
        'date': day,
        'time':
            '${t.hour.toString().padLeft(2, "0")}:${t.minute.toString().padLeft(2, "0")}',
        'customTime': true,
      },
    ]);
  }
}
