import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'El enlace completa los datos y pegar abre la vista previa sin borrar cambios',
    (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = Store()..admin = true;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.getData') {
            return {'text': 'G   D\nUna voz'};
          }
          return null;
        },
      );
      await t.pumpWidget(const Worship());
      editSong();
      await t.pumpAndSettle();
      await t.enterText(
        find.byType(TextField).first,
        'https://www.cifraclub.com/gerry-marquez/eres-digno-de-gloria/',
      );
      await t.pumpAndSettle();
      expect(find.text('Incluir letra y acordes'), findsOneWidget);
      await t.tap(find.text('Completar título y artista'));
      await t.pumpAndSettle();
      expect(find.text('Gerry Marquez'), findsOneWidget);
      expect(find.text('Eres Digno De Gloria'), findsOneWidget);
      await t.tap(find.text('Pegar letra y acordes'));
      await t.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      await t.tap(find.text('Editar'));
      await t.pumpAndSettle();
      expect(find.text('[G]Una [D]voz'), findsOneWidget);
      final score = find.widgetWithText(TextField, '[G]Una [D]voz');
      await t.enterText(score, '[A]Otra versión');
      final paste = find.text('Pegar letra y acordes');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await Scrollable.ensureVisible(t.element(paste), alignment: .4);
      await t.pumpAndSettle();
      await t.tap(paste);
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(find.text('[A]Otra versión'), findsOneWidget);
    },
  );
}
