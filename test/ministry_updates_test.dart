import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fixtures.dart';

class CountingStore extends Store {
  int count = 0;
  Completer<void>? pending;
  @override
  Future<void> readContent() async {
    count++;
    await pending?.future;
  }
}

void main() {
  testWidgets('Las pestañas y las ráfagas de cambios comparten lecturas', (
    t,
  ) async {
    final store = CountingStore();
    addTearDown(store.dispose);
    store.pending = Completer();
    for (int i = 0; i < 20; i++) {
      store.onTabChanged();
    }
    expect(store.count, 1);
    for (int i = 0; i < 80; i++) {
      store.onContentChanged();
    }
    await t.pump(const Duration(seconds: 1));
    expect(store.count, 1);
    store.pending!.complete();
    await t.pump();
    expect(store.count, 2);
    store.onTabChanged();
    await t.pump();
    expect(store.count, 2);
    await store.refresh();
    expect(store.count, 3);
  });
  testWidgets('Texto libre y color independiente por sección', (t) async {
    final ctl = StructureController({});
    addTearDown(ctl.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: SingleChildScrollView(child: structureEditor(ctl)),
        ),
      ),
    );
    const raw =
        'Intro\nVerso 1\n  Solo voces\n\nVerso 2\nPre-coro / Coro//Coro\nPuente ×2';
    await t.enterText(find.byType(TextField), raw);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ActionChip, 'Coro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Azul'));
    await t.pumpAndSettle();
    final copy = StructureController({
      'structure': ctl.text,
      'structureColors': ctl.colors,
    });
    addTearDown(copy.dispose);
    final span = copy.buildTextSpan(
      context: t.element(find.byType(TextField)),
      withComposing: false,
    );
    expect(span.toPlainText(), raw);
    final labels = span.children!.whereType<TextSpan>();
    for (final separator in ['/', '//']) {
      expect(
        labels.singleWhere((s) => s.text == separator).style!.color,
        green,
      );
      expect(find.widgetWithText(ActionChip, separator), findsNothing);
    }
    expect(labels.where((s) => s.text == 'Coro').length, 2);
    expect(
      labels
          .where((s) => s.text == 'Coro')
          .every((s) => s.style?.color == const Color(0xff81caff)),
      isTrue,
    );
    expect(labels.firstWhere((s) => s.text == 'Verso 1').style!.color, green);
    expect(sectionKey('Pre-coro'), sectionKey('Precoro'));
  });
  testWidgets('Agenda en ancho reducido y con fuente grande', (t) async {
    t.view.physicalSize = const Size(320, 850);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final rehearsal = event(
      '2027-01-04',
      'Ensayo',
      title: 'Ensayo · martes y domingo AM',
      time: '20:30',
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(1.5)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ListView(
                  children: [
                    for (final r in [rehearsal, event('2027-01-09', 'Sábado')])
                      box(c, eventTile(r), padding: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (final icon in [Icons.mic_rounded, Icons.church_rounded]) {
      final rect = t.getRect(find.byIcon(icon));
      expect(rect.left, greaterThanOrEqualTo(32));
      expect(rect.right, lessThan(100));
    }
    expect(t.takeException(), isNull);
  });
  testWidgets('La estructura se puede consultar sin ser administrador', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = CountingStore();
    addTearDown(db.dispose);
    db.records['s0'] = sample().first
      ..['structure'] = 'Estrofa x2\nCoro\nCoro\nFinal';
    await t.pumpWidget(const MaterialApp(home: SongView('s0', ['s0'])));
    await t.tap(find.text('Estructura'));
    await t.pumpAndSettle();
    expect(
      find.text('Estrofa x2\nCoro\nCoro\nFinal', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('01'), findsNothing);
    expect(find.text('Editar canción'), findsNothing);
  });
}
