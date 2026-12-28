# NB4 Worship

Aplicación Flutter para el ministerio de alabanza de Nazareno Barrio 4.

## Probar la aplicación

El acceso público permite consultar canciones, agenda, repertorios publicados, avisos y material espiritual. El directorio, las peticiones y los borradores requieren autorización. En **Mi cuenta** inicia sesión para administrar. Los cambios de tonalidad se descartan al salir de la canción.

En **Agenda → Programar mes** selecciona los martes y los turnos de domingo. Los sábados se generan automáticamente. Abre un evento para preparar el repertorio. Para actualizar las estadísticas, selecciona **Realizado** y marca lo interpretado.

En **Cancionero → +** pega una URL de Cifra Club o LaCuerda para completar título y artista. Para una transcripción autorizada de Cifra Club, marca **Incluir letra y acordes** y pulsa **Importar canción**. Si el sitio permite la lectura directa y publica el texto en un bloque preformateado, aparecerá una vista previa. El sitio puede rechazar el acceso o el navegador puede bloquearlo.

También puedes copiar tu transcripción y pulsar **Pegar letra y acordes**. La app reconoce tanto los acordes encima de la letra como los acordes entre corchetes. Usa [G] delante de la sílaba correspondiente y {Coro} para una sección. Revisa tono, duración, compás y BPM antes de guardar.

## Desarrollo

Flutter 3.44.4. Desde la raíz ejecuta `flutter pub get`, `flutter test` y `flutter run -d edge`. Para Android usa `flutter run` con un dispositivo o emulador. iOS requiere macOS y Xcode.

Render ejecuta `bash deploy/build.sh` desde main y publica build/web. El trabajador de servicio guarda recursos estáticos del mismo origen. Las canciones seleccionadas se guardan en el dispositivo del usuario. No guardes mensajes confidenciales en el área de oración compartida.

## Acceso al ministerio

La migración inicial de supabase/migrations ya está aplicada al proyecto NB4 Worship. Para otra instancia vacía, aplícala una sola vez y utiliza `--dart-define-from-file=config.local.json` con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY. Solo se usa una clave publicable en el cliente.

Al crear un usuario en Supabase Auth, el responsable de la base de datos debe habilitar su UUID en public.nb4_access con el rol admin o member. El directorio de integrantes es independiente de esas cuentas. No se admite el alta de administradores desde el dispositivo.

Los horarios y el versículo diario toman como referencia la hora de la iglesia (UTC−5). El catálogo inicial contiene ocho pasajes para revisar con el ministerio. Los enlaces externos requieren conexión.

## Calendario y recordatorios

Guarda el programa de cada mes para generar los cultos y sus ensayos. El martes a las 20:00 y el domingo a las 09:00 comparten el ensayo del lunes a las 20:30 y la lista de canciones. El sábado a las 20:00 ensaya miércoles a las 20:30 y sábado a las 18:30. El domingo a las 19:30 ensaya viernes a las 20:30 y domingo a las 18:00. Se puede reprogramar un ensayo desde su ficha.

En **Más → Recordatorios** cada dispositivo solicita permiso. Android consulta el programa público en segundo plano y usa alarmas aproximadas. El ahorro de batería puede retrasarlas. En iPhone añade la web a Inicio desde Safari y abre ese icono antes de activar los avisos.

Para desplegar en otra instancia aplica la migración inicial y 202612280001_public.sql. Para Web Push aplica 202612280002_push.sql en la instancia correspondiente y despliega supabase/functions/nb4 con `supabase functions deploy nb4 --no-verify-jwt --project-ref <ref>`. La ruta de entrega valida un secreto de cron de la tabla privada. Las suscripciones web son públicas y solo se aceptan endpoints de servicios de notificaciones admitidos. Ajusta el origen, las URLs y la clave publicable de Android si cambias de proyecto. Comprueba la respuesta de /key desde el origen autorizado y los resultados de cron. No copies secretos de servidor al cliente.

El enlace original de YouTube proporciona la miniatura. El editor intenta consultar la duración y pide confirmación manual si no está disponible.
