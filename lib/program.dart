part of 'main.dart';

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
      'status': e['status'] == 'Realizado' ? 'Publicado' : e['status'],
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
  List<RowData> deleted,
) {
  final put = <String, RowData>{for (final e in edits) e['id']: e};
  final drop = <String, RowData>{for (final e in deleted) e['id']: e};
  final services = {...records, ...put}
    ..removeWhere(
      (k, v) =>
          drop.containsKey(k) || v['kind'] != 'event' || v['linked'] != null,
    );
  final affected = <String>{};
  for (final e in [...edits, ...deleted]) {
    affected.addAll(practices(e).map<String>((p) => p['id']));
    final monday = sharedMonday(e);
    if (monday == null || drop.containsKey(e['id'])) continue;
    for (final other in services.values.toList()) {
      if (other['id'] == e['id'] || sharedMonday(other) != monday) continue;
      final copyExisting =
          !records.containsKey(e['id']) && e['status'] == 'Pendiente';
      final source = copyExisting ? other : e,
          target = copyExisting ? e : other;
      if (target['status'] == 'Realizado') continue;
      final row = {
        ...target,
        'items': source['items'],
        'status': source['status'] == 'Realizado'
            ? 'Publicado'
            : source['status'],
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
