# NB4 Worship

Aplicación Flutter para el ministerio de alabanza de Nazareno Barrio 4.

## Probar la aplicación

Al abrir sin sesión se muestra una demostración local. En **Mi cuenta** puedes cambiar entre los dos roles de prueba. La edición de estos ejemplos solo afecta al dispositivo. Los cambios de tonalidad se descartan al salir de la canción.

En **Agenda → Programar mes** selecciona los martes y los turnos de domingo. Los sábados se generan automáticamente. Abre un evento para preparar el repertorio. Para actualizar las estadísticas, selecciona **Realizado** y marca lo interpretado.

En **Cancionero → +** pega una URL de Cifra Club o LaCuerda para completar título y artista. Para una transcripción autorizada de Cifra Club, marca **Incluir letra y acordes** y pulsa **Importar canción**. Si el sitio permite la lectura directa y publica el texto en un bloque preformateado, aparecerá una vista previa. El sitio puede rechazar el acceso o el navegador puede bloquearlo.

También puedes copiar tu transcripción y pulsar **Pegar letra y acordes**. La app reconoce tanto los acordes encima de la letra como los acordes entre corchetes. Usa [G] delante de la sílaba correspondiente y {Coro} para una sección. Revisa tono, duración, compás y BPM antes de guardar.

## Desarrollo

Flutter 3.44.4. Desde la raíz ejecuta `flutter pub get`, `flutter test` y `flutter run -d edge`. Para Android usa `flutter run` con un dispositivo o emulador. iOS requiere macOS y Xcode.

Render ejecuta `bash deploy/build.sh` desde main y publica build/web. El trabajador de servicio guarda recursos estáticos del mismo origen. Las canciones seleccionadas se guardan en el dispositivo del usuario. No guardes mensajes confidenciales en el área de oración compartida.

## Acceso al ministerio

La migración inicial de supabase/migrations ya está aplicada al proyecto NB4 Worship. Para otra instancia vacía, aplícala una sola vez y utiliza `--dart-define-from-file=config.local.json` con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY. Solo se usa una clave publicable en el cliente.

Al crear un usuario en Supabase Auth, el responsable de la base de datos debe habilitar su UUID en public.nb4_access con el rol admin o member. El directorio de integrantes es independiente de esas cuentas. La interfaz de demostración no tiene acceso a las tablas. No se admite el alta de administradores desde el dispositivo.

Los horarios y el versículo diario toman como referencia la fecha local del equipo. El catálogo inicial contiene ocho pasajes para revisar con el ministerio. Los enlaces externos requieren conexión.
