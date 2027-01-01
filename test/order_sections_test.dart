import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/main.dart';
import 'package:nb4_worship/music.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fixtures.dart';

void main() {
  test('Solo, puente y final se distinguen de la letra', () {
    const lyrics = 'Solo en Jesús\nAl final del puente\nNunca estoy solo';
    const raw =
        '$lyrics\r\n//Puente ×2//\n[Solo]\nSolo de guitarra\nSolo instrumental\nFinal\nVerso 1 / Coro';
    final labels = structureLabels(raw).toList();
    expect(labels.map((m) => m.text), [
      '//',
      'Puente',
      '//',
      'Solo',
      'Solo de guitarra',
      'Solo instrumental',
      'Final',
      'Verso 1',
      '/',
      'Coro',
    ]);
    for (final m in labels) {
      expect(raw.startsWith(m.text, m.start), isTrue);
    }
    expect(normalizeScore(lyrics), lyrics);
    expect(normalizeScore('Solo de guitarra'), '{Solo de guitarra}');
  });

  testWidgets('Arrastrar y guardar el orden requiere administración', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = Store();
    for (final row in sample()) {
      db.records[row['id']] = row;
    }
    final service = db.records.values.firstWhere(
      (r) => r['status'] == 'Publicado',
    );
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        scaffoldMessengerKey: messenger,
        home: const Scaffold(),
      ),
    );
    setPage(service);
    await t.pumpAndSettle();
    final order = find.text('Ordenar canciones');
    expect(order, findsNothing);
    pop();
    await t.pumpAndSettle();
    db.admin = true;
    setPage(service);
    await t.pumpAndSettle();
    await t.ensureVisible(order);
    await t.tap(order);
    await t.pumpAndSettle();
    final handles = find.byIcon(Icons.drag_handle_rounded);
    final target = t.getCenter(handles.at(2)) + const Offset(0, 24);
    final gesture = await t.startGesture(t.getCenter(handles.first));
    await t.pump();
    await gesture.moveBy(const Offset(0, 10));
    await t.pump();
    final origin = t.getCenter(handles.first);
    for (var step = 1; step <= 16; step++) {
      await gesture.moveTo(Offset.lerp(origin, target, step / 16)!);
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.pumpAndSettle();
    await gesture.up();
    await t.pumpAndSettle();
    expect(db.records[service['id']]!['items'].first, 's0');
    await t.tap(find.text('Guardar orden'));
    await t.pumpAndSettle();
    expect(db.records[service['id']]!['items'], ['s1', 's2', 's0', 's3', 's4']);
  });
}
