import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/main.dart';
import 'package:nb4_worship/music.dart';

void main() {
  for (final width in [320.0, 1100.0]) {
    testWidgets('Vista previa y lectura a $width', (t) async {
      t.view.physicalSize = Size(width, 850);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final preview in [true, false]) {
        final song = normalizeScore(
          '[Intro] D C D C\n[D][C][D][C]\nUna pa[G]labra',
        );
        Widget sheet(BuildContext c) =>
            score(c, song, preview ? 0 : 2, 19, true);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              colorScheme: const ColorScheme.dark(primary: green),
            ),
            home: Builder(
              builder: (c) =>
                  Scaffold(body: preview ? sheet(c) : Builder(builder: sheet)),
            ),
          ),
        );
        await t.pumpAndSettle();
        final lyric = find.textContaining('Una palabra');
        expect(lyric, findsOneWidget);
        final rich = t.widget<RichText>(
          find.descendant(of: lyric, matching: find.byType(RichText)),
        );
        expect(rich.text.style!.color, Colors.white);
        expect(rich.text.style!.decoration, TextDecoration.none);
        final rows = find.byType(Wrap);
        expect(rows, findsNWidgets(2));
        for (int i = 0; i < 2; i++) {
          final notes = find.descendant(
            of: rows.at(i),
            matching: find.byType(Text),
          );
          expect(
            t.widgetList<Text>(notes).map((w) => w.data),
            preview ? ['D', 'C', 'D', 'C'] : ['E', 'D', 'E', 'D'],
          );
          for (int j = 1; j < 4; j++) {
            final prev = t.getRect(notes.at(j - 1)),
                current = t.getRect(notes.at(j));
            expect(current.top, prev.top);
            expect(current.left, greaterThan(prev.right));
          }
        }
        final note = find.text(preview ? 'G' : 'A');
        expect(t.getRect(note).bottom, lessThanOrEqualTo(t.getRect(lyric).top));
        expect(t.getRect(note).left, greaterThan(t.getRect(lyric).left));
        expect(t.widget<Text>(note).style!.color, green);
        expect(t.takeException(), isNull);
      }
    });
  }
}
