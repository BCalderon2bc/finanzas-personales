# Notificaciones web de Mi Billete

Preparado para https://mi-billete.pages.dev. Incluye solo archivos nuevos o modificados; cópialos conservando sus rutas sobre el proyecto actualizado. No sustituye todo el proyecto. No agrega dependencias Flutter ni requiere un proyecto Firebase.

## Qué queda implementado

- Configuraciones → Notificaciones web: activar/desvincular este navegador, elegir horario y zona horaria, ocultar nombres y montos, enviar una prueba y revisar pendientes.
- Un resumen diario por navegador, si hay recordatorios elegibles. Se usan los tipos, anticipación y activación de Configuraciones → Inicio y recordatorios. No vuelve a aparecer el bloque de recordatorios en Inicio.
- Al tocar un aviso se abre la lista de pendientes actualizada; se revisa la sesión antes de navegar. La prueba abre la configuración.
- Separación por usuario, desvinculación al cerrar sesión, suscripciones privadas, cola con bloqueo temporal, reintentos limitados y desactivación de suscripciones vencidas. Los pendientes se vuelven a consultar antes de enviarse.
- Privacidad activada por defecto. Las claves privadas nunca van en la web. Los montos de avisos con detalle usan dos decimales redondeados hacia arriba por magnitud, conservando el dato original.

## Activación, en este orden

1. **Base de datos.** En Supabase SQL Editor ejecuta `sql/01_web_push.sql`. Requiere que ya exista `app_reminders_v1(date)` del paquete anterior `funciones_personales.sql`. Este SQL comprueba ese requisito. Se puede repetir sin borrar datos.

2. **Generar claves una sola vez.** Desde la raíz del proyecto, con Node.js instalado, ejecuta lo siguiente usando tu correo real:

   ```sh
   node tools/configurar_web_push.mjs --subject=mailto:TU_CORREO_REAL --origin=https://mi-billete.pages.dev
   ```

   Crea la clave pública en `web/push-config.js` y las credenciales en `.push-secrets.env`, y excluye ese archivo de Git. Conserva una copia privada de los secretos. No pegues su contenido en chats ni lo subas a Cloudflare. No vuelvas a generar claves con cada compilación: una rotación requiere volver a suscribir los navegadores.

3. **Servidor Supabase.** Con Supabase CLI instalada, inicia sesión y vincula el proyecto si todavía no está vinculado:

   ```sh
   supabase login
   supabase link --project-ref tzafbupjhxrqgeptiust
   supabase secrets set --env-file .push-secrets.env
   supabase functions deploy web-push-dispatch --no-verify-jwt
   ```

   `--no-verify-jwt` permite que el cron use su propio secreto; la función verifica ese secreto o valida la sesión del usuario contra Supabase Auth. No deja el envío abierto. Las credenciales `SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY` las proporciona Supabase al servidor: no las copies a la aplicación.

   Alternativa si gestionas funciones desde el panel: crea `web-push-dispatch` con ambos archivos de `supabase/functions/web-push-dispatch/`, añade los cinco secretos de `.push-secrets.env` en Edge Functions → Secrets y desactiva la comprobación JWT de la puerta de entrada para esa función, conservando su validación interna. No subas solo `index.ts`: también necesita `core.mjs`.

4. **Publicar la web.** Compila y publica el proyecto como acostumbras en Cloudflare Pages. Incluye la clave pública generada y los tres archivos `push-*.js`. Si tu proceso ejecuta `flutter build web --release`, publica `build/web`.

   Conserva las reglas de `web/_headers`. Si ya tienes reglas propias en ese archivo, **combina** las incluidas; no borres las anteriores. No cambia el service worker de Flutter: las notificaciones usan un receptor separado bajo `/push-scope/`. Usa la URL principal; los dominios de vista previa de Cloudflare quedan fuera del origen permitido para enviar pruebas.

5. **Programar el envío.** En Supabase activa Cron (`pg_cron`), `pg_net` y Vault si no están disponibles. En Vault crea estos dos secretos mediante el panel:

   | Nombre | Valor |
   | --- | --- |
   | `web_push_dispatch_url` | `https://tzafbupjhxrqgeptiust.supabase.co/functions/v1/web-push-dispatch` |
   | `web_push_cron_secret` | El valor de `WEB_PUSH_CRON_SECRET` de tu archivo privado |

   Después ejecuta `sql/02_programar_envio.sql`. Revisa cada 15 minutos y envía durante la hora local elegida. Por ejemplo, 09:00 significa envío normalmente dentro de esa hora, según ejecución y disponibilidad. Repetir el SQL actualiza el mismo trabajo programado.

6. **Activar en el navegador.** Entra a tu cuenta en la web publicada → Configuraciones → Notificaciones web → Activar este navegador. Acepta el permiso. Activa el envío de recordatorios, guarda horario/privacidad y pulsa Enviar notificación de prueba. Una prueba no necesita vencimientos pendientes. Activa también los recordatorios y tipos deseados en Inicio y recordatorios.

## Comprobación después de publicar

- La prueba debe aparecer y, al tocarla, abrir la configuración de tu sesión.
- Un vencimiento elegible debe aparecer en Ver recordatorios pendientes y generar el resumen en la hora elegida. Un pago registrado antes de validar el envío lo excluye.
- Al cerrar sesión se desvincula ese navegador. Al volver a entrar actívalo otra vez si deseas recibir avisos.
- Prueba con la pestaña cerrada. La recepción depende del navegador, permisos del sistema, conexión y ahorro de energía; no garantiza entrega si el navegador o el sistema están completamente detenidos.
- Si la prueba falla, comprueba permisos del sitio, que coincidan ambas claves VAPID, el despliegue de los dos archivos del servidor y los secretos. Revisa el estado de Edge Functions y del cron sin publicar registros con datos privados.

## Qué está comprobado y qué falta

Se ejecutaron pruebas locales de SQL con PostgreSQL mediante PGlite, JavaScript, cifrado/firma VAPID sin red, aislamiento de sesiones, navegador simulado y análisis estático de Dart. El puente Dart/JavaScript compila. Las pruebas no envían notificaciones reales ni usan tus credenciales.

No se han desplegado cambios ni ejecutado SQL en tu Supabase. La entrega real, los permisos reales del navegador y el cron deben verificarse después de los pasos anteriores. No se realizó una compilación completa de Flutter ni una ejecución de Edge Functions en Supabase en este entorno.

## Archivos y mantenimiento

- `lib/`, `web/`: cambios de la app.
- `sql/`: instalación y programación (el segundo archivo se ejecuta al final).
- `supabase/functions/web-push-dispatch/`: servidor con `web-push` fijado en versión 3.6.7.
- `tools/configurar_web_push.mjs`: genera credenciales localmente sin mostrarlas.
- `tests/`: pruebas y resultados; no se publican como parte de la web.

La cola conserva trabajos hasta 30 días y deja de usar navegadores sin actividad durante 90 días. El envío procesa hasta 30 trabajos por ejecución, con cuatro envíos simultáneos y hasta cinco intentos. Es una base para tu uso actual; si aumentan mucho los usuarios, ajusta la frecuencia y capacidad del despachador según la carga observada. Los reintentos pueden duplicar una entrega si el proveedor la aceptó y se perdió la confirmación; el aviso usa una etiqueta diaria para reemplazarlo visualmente.

Para suspender los envíos automáticos:

```sql
select cron.unschedule('mi-billete-web-push');
```

También puedes desactivar el envío global desde la configuración de tu usuario. Android, iPhone y la aplicación de escritorio nativa quedan pendientes para otra fase; este paquete incorpora únicamente Web Push.
