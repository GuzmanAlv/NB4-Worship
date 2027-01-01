import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

Future<int?> readLength(String id) async {
  try {
    final page = await http
        .get(
          Uri.https('www.youtube.com', '/watch', {'v': id}),
          headers: {'Accept-Language': 'es'},
        )
        .timeout(const Duration(seconds: 10));
    final value = RegExp(
      r'"lengthSeconds"\s*:\s*"(\d+)"',
    ).firstMatch(page.body);
    return int.tryParse(value?[1] ?? '');
  } catch (_) {
    return null;
  }
}

Future<String> reminders(bool enabled) => _notification('set', enabled);
Future<String> testNotification() => _notification('test', null);

Future<String> _notification(String method, bool? enabled) async {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return 'Usa la web desde la pantalla de inicio para activar los avisos.';
  }
  try {
    return await const MethodChannel(
          'nb4/reminders',
        ).invokeMethod<String>(method, enabled) ??
        'Permiso no disponible';
  } on MissingPluginException {
    return 'Los recordatorios no están disponibles en esta instalación.';
  } on PlatformException catch (error) {
    debugPrint('Recordatorios: ${error.code}');
    return 'Android no pudo actualizar los recordatorios. Vuelve a intentarlo.';
  }
}
