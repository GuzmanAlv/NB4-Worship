import 'dart:js_interop';

@JS('nb4Length')
external JSPromise<JSNumber> _read(JSString id);
Future<int?> readLength(String id) async {
  try {
    return (await _read(id.toJS).toDart).toDartInt;
  } catch (_) {
    return null;
  }
}

@JS('nb4Reminders')
external JSPromise<JSString> _alerts(JSBoolean enabled);
Future<String> reminders(bool enabled) async {
  try {
    return (await _alerts(enabled.toJS).toDart).toDart;
  } catch (_) {
    return 'No se pudo activar. Revisa el permiso de notificaciones y la conexión.';
  }
}
