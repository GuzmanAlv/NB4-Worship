import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/main.dart';
import 'package:nb4_worship/music.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fixtures.dart';

void main() {
  testWidgets('Inicio intercala los cinco eventos próximos por hora', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = Store();
    final day = dayKey(now.add(const Duration(days: 1)));
    for (final i in [5, 3, 4, 0, 2, 1]) {
      db.records['id$i'] = event(
        day,
        i.isOdd ? 'Ensayo' : 'Culto',
        id: 'id$i',
        title: 'Turno $i',
        time: '1$i:00',
      );
    }
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Home((_) {}))));
    await t.pumpAndSettle();
    expect(find.text('Turno 0'), findsNWidgets(2));
    expect(find.text('Turno 5'), findsNothing);
    var y = t.getTopLeft(find.text('En la agenda')).dy;
    for (var i = 0; i < 5; i++) {
      final next = t.getTopLeft(find.text('Turno $i').last).dy;
      expect(next, greaterThan(y));
      y = next;
    }
  });

  test('El cierre usa la hora de la iglesia, aun al cruzar de día', () {
    final e = event('2027-01-02', 'Ensayo', time: '23:00');
    final before = DateTime(2027, 1, 3, 0, 29);
    expect(eventStatus(e, before), 'Pendiente');
    e['items'] = ['s0'];
    expect(eventStatus(e, before), 'Borrador');
    e['status'] = 'Publicado';
    expect(eventStatus(e, before), 'Publicado');
    expect(eventStatus(e, DateTime(2027, 1, 3, 0, 30)), 'Realizado');
    e['minutes'] = 60;
    expect(eventStatus(e, before), 'Realizado');
    e['time'] = '';
    expect(eventEnd(e), DateTime(2027, 1, 3));
  });

  test(
    'La publicación se comparte, el cierre y las correcciones son independientes',
    () {
      final tue = event('2027-01-05', 'Noche')..['items'] = ['s0'];
      final sun = event('2027-01-10', 'Mañana');
      final rows = <String, RowData>{sun['id']: sun};
      void apply(RowData e, DateTime at) {
        for (final row in plan(rows, [e], [], at: at).put) {
          rows[row['id']] = row;
        }
      }

      final before = DateTime(2027, 1, 3);
      apply(tue, before);
      expect(rows.length, 3);
      expect(rows.values.every((e) => e['status'] == 'Borrador'), isTrue);
      apply({...tue, 'status': 'Publicado'}, before);
      expect(rows.values.every((e) => e['status'] == 'Publicado'), isTrue);
      final after = DateTime(2027, 1, 6);
      apply({
        ...tue,
        'status': 'Realizado',
        'items': ['s1'],
      }, after);
      expect(rows[sun['id']]!['items'], ['s0']);
      apply({...rows[sun['id']]!, 'items': []}, after);
      expect(rows[sun['id']]!['status'], 'Pendiente');
      expect(rows[tue['id']]!['items'], ['s1']);
      expect(rows.values.singleWhere((e) => e['slot'] == 'Ensayo')['items'], [
        's0',
      ]);
    },
  );

  test('Historial sin ensayos, admite corregir incluso a cero canciones', () {
    final store = Store();
    for (final slot in ['Sábado', 'Ensayo']) {
      store.records[slot] = event('2020-01-04', slot)
        ..addAll({
          'status': 'Publicado',
          'items': ['s0'],
          'played': [],
        });
    }
    expect(store.history('s0'), hasLength(1));
    store.records['Sábado']!['status'] = 'Realizado';
    expect(store.history('s0'), isEmpty);
  });

  testWidgets(
    'Publicar desde la ficha alcanza los ensayos y protege borradores',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = Store();
      final e = event('2099-01-03', 'Sábado')
        ..addAll({
          'status': 'Borrador',
          'items': ['s0'],
        });
      db.records[e['id']] = e;
      db.records['s0'] = sample().first;
      expect(db.agenda(DateTime(2099, 1, 3), 1).single['items'], isEmpty);
      db.admin = true;
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          scaffoldMessengerKey: messenger,
          home: const Scaffold(),
        ),
      );
      setPage(e);
      await t.pumpAndSettle();
      final publish = find.text('Publicar repertorio');
      await t.ensureVisible(publish);
      await t.tap(publish);
      await t.pumpAndSettle();
      expect(publish, findsNothing);
      expect(db.all('event'), hasLength(3));
      expect(db.all('event').every((r) => r['status'] == 'Publicado'), isTrue);
    },
  );
}
