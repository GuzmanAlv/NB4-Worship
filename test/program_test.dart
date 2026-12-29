import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/main.dart';
import 'package:nb4_worship/video.dart';

void main() {
  test('Agenda semanal y mensual conservan solo los próximos turnos', () {
    final store = Store();
    final rows = [
      event('2027-01-01', 'Ensayo', time: '20:30'),
      event('2027-01-02', 'Ensayo', time: '18:30'),
      event('2027-01-03', 'Mañana'),
      event('2027-01-03', 'Noche'),
      event('2027-01-04', 'Ensayo', time: '20:30'),
      event('2027-01-05', 'Noche')..['status'] = 'Realizado',
    ];
    for (final row in rows) {
      store.records[row['id']] = row;
    }
    for (final admin in [false, true]) {
      store.admin = admin;
      final month = DateTime(2027, 1);
      final at = DateTime(2027, 1, 2, 18, 30);
      final upcoming = store.upcoming(month, 31, at);
      expect(upcoming.first['id'], '2027-01-02-Sábado');
      expect(upcoming.any((e) => e['status'] == 'Realizado'), isFalse);
      expect(
        upcoming.where((e) => e['slot'] == 'Ensayo').single['date'],
        '2027-01-04',
      );
      final week = DateTime(2026, 12, 28);
      expect(
        store.upcoming(week, 7, DateTime(2027, 1, 3, 10)).single['slot'],
        'Noche',
      );
      expect(store.upcoming(week, 7, DateTime(2027, 1, 3, 19, 30)), isEmpty);
      expect(
        store.agenda(month, 31).where((e) => e['slot'] == 'Ensayo').length,
        3,
      );
    }
  });
  test('Un evento sin hora aparece hasta que termina el día', () {
    final store = Store();
    final first = DateTime(2027, 1, 4);
    store.records['extra'] = event('2027-01-04', 'Especial', id: 'extra');
    expect(
      store.upcoming(first, 2, DateTime(2027, 1, 4, 23, 59)),
      hasLength(1),
    );
    expect(store.upcoming(first, 2, DateTime(2027, 1, 5)), isEmpty);
  });
  test('Lunes único, dos cultos y transferencia entre meses', () {
    final tue = event('2026-12-29', 'Noche')
      ..addAll({
        'items': ['a'],
        'status': 'Publicado',
      });
    final sun = event('2027-01-03', 'Mañana');
    final a = plan({tue['id']: tue}, [sun], []);
    final rows = <String, RowData>{
      tue['id']: tue,
      for (final e in a.put) e['id']: e,
    };
    expect(rows.length, 3);
    expect(rows[sun['id']]!['items'], ['a']);
    expect(rows['practice:2026-12-28:20:30']!['items'], ['a']);
    final y = plan(rows, [
      {
        ...sun,
        'items': ['b'],
        'status': 'Publicado',
      },
    ], []);
    expect(y.put.every((r) => r['items'].single == 'b'), isTrue);
    expect(plan(rows, [], [sun]).drop.length, 1);
    expect(plan(rows, [], [sun, tue]).drop.length, 3);
  });
  test('Horarios de sábado y domingo noche, cambio de año', () {
    final sat = event('2027-01-02', 'Sábado'),
        night = event('2027-01-03', 'Noche');
    expect(sat['time'], '20:00');
    expect(night['time'], '19:30');
    expect(event('2027-01-03', 'Mañana')['time'], '09:00');
    expect(event('2027-01-05', 'Noche')['time'], '20:00');
    expect([...practices(sat), ...practices(night)].map((r) => r['id']), [
      'practice:2026-12-30:20:30',
      'practice:2027-01-02:18:30',
      'practice:2027-01-01:20:30',
      'practice:2027-01-03:18:00',
    ]);
  });
  test('Enlaces originales', () {
    for (final s in [
      'youtu.be/1234567890_?si=z',
      'music.youtube.com/watch?v=1234567890_',
      'youtube.com/shorts/1234567890_',
    ]) {
      expect(videoId('https://$s'), '1234567890_');
    }
    expect(videoId('https://fake.youtube.com/watch?v=1234567890_'), isNull);
  });
}
