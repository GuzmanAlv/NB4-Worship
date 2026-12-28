import 'fixtures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nb4_worship/main.dart';
import 'package:nb4_worship/music.dart';

void main() {
  test('Tonos, inversiones y acordes complejos', () {
    expect(shift('Bbmaj7/D', 2), 'Cmaj7/E');
    expect(shift('Em7', -2), 'Dm7');
    expect(shift('C#sus4', 12), 'C#sus4');
    expect(shift('G/B', 1), 'Ab/C');
    expect(shift('Coro', 4), 'Coro');
  });
  test('Importar y convertir', () {
    expect(normalizeScore('G    Em\nCanto hoy'), '[G]Canto[Em] hoy');
    expect(
      fromLink(
        'https://acordes.lacuerda.net/banda_uno/nuevo_dia.shtml',
      )['title'],
      'Nuevo Dia',
    );
    expect(fromLink('javascript:alert(1)'), isEmpty);
    expect(slots(7), ['Mañana', 'Noche']);
  });
  for (final size in [const Size(375, 812), const Size(1366, 900)]) {
    testWidgets('Inicio y ficha en $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = Store()..admin = true;
      for (final e in sample()) {
        db.records[e['id']] = e;
      }
      await t.pumpWidget(const Worship());
      await t.pumpAndSettle();
      expect(find.text('Ver repertorio'), findsOneWidget);
      final account = t.getRect(find.byType(ActionChip));
      final bell = t.getRect(
        find.widgetWithIcon(IconButton, Icons.notifications_none_rounded),
      );
      expect(
        account.right,
        closeTo(size.width - (size.width >= 930 ? 34 : 16), 1),
      );
      expect(bell.right, closeTo(account.left, 1));
      await t.tap(find.text('Un canto nuevo').first);
      await t.pumpAndSettle();
      expect(find.text('Tono original'), findsOneWidget);
      expect(find.text('112 BPM'), findsOneWidget);
      expect(find.text('Tap'), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.byTooltip('Iniciar metrónomo'), findsNothing);
      expect(find.text('Acordes'), findsOneWidget);
      await t.tap(find.byTooltip('Subir semitono'));
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(find.byKey(const ValueKey('tonalidad'))).data,
        'Ab',
      );
      expect(find.text('Ab'), findsWidgets);
      expect(find.text('112 BPM'), findsOneWidget);
      expect(db.records['s0']!['key'], 'G');
      await t.tap(find.text('Siguiente'));
      await t.pumpAndSettle();
      expect(find.text('En tu presencia'), findsOneWidget);
      expect(find.text('72 BPM'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Agenda'));
      await t.pumpAndSettle();
      expect(find.text('Programar mes'), findsOneWidget);
      db.admin = false;
      db.changed();
      await t.pumpAndSettle();
      expect(find.text('Programar mes'), findsNothing);
    });
  }
}
