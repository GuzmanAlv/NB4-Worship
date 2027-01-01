import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb4_worship/device.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nb4/reminders');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('Android no deriva a la web ante errores de programación', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'schedule_failed');
    });
    expect(await reminders(true), contains('Android'));
  });

  test(
    'La prueba solo llama al aviso local y no toca la programación',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        expect(call.arguments, isNull);
        return 'ok';
      });
      expect(await testNotification(), 'ok');
      expect(calls, ['test']);
    },
  );

  test(
    'Android conserva la respuesta sobre permisos y la desactivación',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'set');
        return call.arguments == true ? 'Permiso pendiente' : 'ok';
      });
      expect(await reminders(true), 'Permiso pendiente');
      expect(await reminders(false), 'ok');
    },
  );
}
