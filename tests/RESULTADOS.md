# Validación local

- SQL instalado dos veces sin borrar datos; validación de endpoints y zona horaria.
- Lectura de suscripciones y ajustes limitada al propietario; usuarios sin acceso a la cola ni funciones del despachador.
- Pruebas limitadas a tres por hora y al navegador del usuario; el despachador de pruebas solo reclama trabajos de la sesión validada.
- Bloqueo de trabajos, verificación de identificador temporal, espera entre reintentos, resumen único por fecha y recuperación de identidad de servidor.
- Pendiente pagado excluido antes del envío; cambio de propietario elimina trabajos anteriores; suscripción inválida desactivada.
- 14 pruebas JavaScript: origen y autenticación, privacidad, redondeo, errores del proveedor, permiso solo por acción del usuario, apertura desde aviso, separación del worker de Flutter, sesión anterior, generación y conservación de claves y cifrado/firma offline.
- Análisis de todos los archivos Dart: sin errores. Permanecen dos advertencias previas ajenas a estos cambios (variables/importación sin uso en tarjetas y préstamos por cobrar).
- Tipos del adaptador TypeScript comprobados localmente con declaraciones equivalentes de Deno; no se ejecutó Deno ni se contactó al proveedor.
- Puente Dart/JavaScript compilado con `dart compile js`.

Pendiente en producción: compilación Flutter completa, despliegue Edge Functions, permiso real del navegador, prueba de entrega y ejecución programada. No se enviaron mensajes reales.

Para repetir las pruebas desde la raíz del proyecto (Node.js 20 o superior):

```sh
npm ci --prefix tests --ignore-scripts
node --test tests/*.test.mjs
```

`tests/fixture.sql` crea exclusivamente una base de prueba vacía dentro de PGlite. No debe ejecutarse en Supabase. Las pruebas SQL usan el esquema relevante y la función de recordatorios existente como fixture; no sustituyen tus migraciones de producción.
