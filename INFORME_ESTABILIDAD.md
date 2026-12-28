# Revisión de estabilidad por módulos

24/12/2026 · Mi Billete / finanzas_personales

## Resultado

La base revisada pasó las comprobaciones ejecutadas, pero todavía hay riesgos que conviene resolver antes de considerarla lista para muchos años de uso o varios usuarios. Se corrigieron fallos verificables en el código disponible. No se modificó información financiera de producción.

Esta revisión comprende cuentas/efectivo, tarjetas y deudas por pagar, sus cálculos compartidos, algunos recorridos de guardado y pruebas existentes de servidor. No equivale a una auditoría completa de Supabase, de cuentas compartidas ni del despliegue publicado. La copia revisada es la que conserva los últimos ajustes de esta conversación.

## Hallazgos corregidos

| Módulo | Hallazgo | Corrección y alcance |
|---|---|---|
| Tarjetas · alta | La página completaba tasas anuales faltantes con una tabla fija de terminaciones personales. Otra tarjeta con esa misma terminación podía recibir una tasa que nadie configuró. Además, el criterio anterior descartaba una tasa guardada de cero. | Se retiró la tabla. Solo se usan tasas guardadas por moneda y, para compatibilidad, la tasa antigua en su propia moneda. Cero es válido; faltar una tasa no implica tasa cero. Revisa Editar tarjeta si antes dependías de los valores precargados. |
| Deudas · media | Había un `debugger()` activo después de cerrar el formulario de abono. Podía detener el flujo con depurador conectado. | Eliminado junto con el import de depuración. |
| Deudas · media | Crear/editar capturaba el usuario después del diálogo. Un formulario iniciado en una sesión podía terminar guardándose con otra. Tampoco se bloqueaban entradas repetidas al formulario durante toda su apertura. | Usuario capturado antes de abrir, bloqueo durante el formulario y comprobación antes/después de guardar. Se reforzó también el registro de abonos. Esto complementa RLS; no lo reemplaza. |
| Cuentas · media | La confirmación de desactivar obtenía el usuario después del diálogo. | Ahora conserva y comprueba la sesión que inició la acción. |
| Importes · media | Saldo inicial y formularios de pagos usaban `double` para leer o enviar importes. Cerca del límite de precisión podía cambiar una millonésima. | Lectura con el parser decimal y envío como decimal exacto. Validación de precisión y rangos. Los dos decimales de pantalla no alteran el dato guardado. Un importe inválido en el borrador del abono aparece por revisar. |
| Tarjetas · media | La conversión del límite compartido usaba división/multiplicación en coma flotante, diferente del convertidor exacto utilizado en otros análisis. | Conversión racional con el convertidor común. Sin tasa necesaria, moneda válida o rango exacto, el resultado queda por revisar. |
| Cuentas · defensa del cálculo | El helper local de saldos dependía de que quien lo llamara hubiera retirado antes movimientos y pagos anulados. | El helper descarta explícitamente anulados antes de calcular o validar su moneda/tipo. La pantalla principal sigue utilizando su RPC de saldos; esto endurece el cálculo local de respaldo. |
| Deudas · rendimiento | Se descargaban los pagos para sumar capital y después volvían a descargarse dentro de las cuotas. | Se reutilizan los pagos que ya trae la carga de cuotas y se cargan deudas/cuotas en paralelo. Se elimina una descarga paginada completa por actualización. Todavía queda trabajo para acotar el resto del historial. |

El control de sesión de pago de tarjetas también se comprueba al recibir la respuesta antes de continuar con sus comprobantes y mensaje de éxito.

## Reglas verificadas que se conservaron

- El saldo de cuenta incorpora entradas, salidas, transferencias y pagos una vez. Una transferencia FX utiliza el importe original y el importe del destino.
- En una tarjeta, compras/cargos aumentan deuda; pagos y devoluciones la reducen. Un flotante reserva límite sin convertirse todavía en deuda procesada.
- Un pago de tarjeta no se vuelve a reconocer como gasto financiero. Una devolución reduce gasto una sola vez. Un retiro de efectivo distingue capital recibido y comisión.
- En deudas, solo el capital abonado reduce el principal. Intereses y cargos son gasto financiero.
- En el esquema revisado, `fee_amount` YA contiene el seguro y los demás cargos; `insurance_amount` permite separar visualmente su composición. Sumarlo otra vez al total duplicaría el seguro. No se cambió este contrato.
- Anular un pago hace que deje de cubrir su corte/cuota. Si falta el registro de un pago vinculado, el cálculo devuelve un estado por revisar en lugar de inventar que está cubierto.
- Una cuota archivada no forma parte del plan vigente. Archivar un corte conserva sus cuotas vinculadas; anularlo permite revisarlas otra vez. Se verificó la corrección anterior de tasa cero.
- Se mantienen seis decimales en cálculos/importes exactos y dos decimales visibles con redondeo habitual.

## Comprobaciones realizadas

| Conjunto | Cantidad | Resultado |
|---|---:|---|
| Lógica de módulos y regresiones nuevas | 33 | Correctas |
| Consistencia entre dashboard, reglas financieras y exportaciones | 31 | Correctas |
| Agenda tasa cero | 18 | Correctas |
| SQL: resumen exacto de cuenta y autorización | 11 | Correctas |
| SQL: cierre/revisión financiera, conversiones, auditoría y aislamiento en los casos del fixture | 34 | Correctas |
| SQL: eliminación protegida de abonos anulados | 16 | Correctas |
| **Total de casos distintos** | **143** | **Correctos** |

El test nuevo se entrega como `tools/check_module_stability.dart`. También se comprobó ejecutándolo con sus rutas de entrega. El análisis estático de cuentas, tarjetas, deudas, datos, utilidades y ayuda terminó sin errores ni advertencias; permanecen tres avisos informativos previos por APIs obsoletas/import innecesario.

Las pruebas SQL ejecutan funciones y parches disponibles sobre un esquema de pruebas en PGlite. No verifican que tu producción tenga exactamente esos mismos parches, políticas ni índices. No hubo compilación Flutter, prueba visual, carga real de años de datos, simulación completa de varias sesiones/dispositivos ni prueba de entrega de comprobantes.

## Prioridades pendientes

| Prioridad | Riesgo identificado | Trabajo recomendado |
|---|---|---|
| Alta | Registro de pagos sin una clave de operación persistente común a todos los puntos de entrada. Si el servidor guarda y se pierde la respuesta, abrir otro formulario y repetir puede crear otro pago. El botón bloqueado no cubre ese caso. | Comando idempotente de servidor y borrador/operación persistente para tarjetas y abonos: reutilizar la misma clave en el reintento, devolver el ID original y distinguir un pago nuevo intencional. Cubrir formulario general, cortes y cuotas. |
| Alta | Algunas pantallas aún cargan historiales enteros: el selector de gastos existentes de un abono usa `loadUserTransactions`; cortes y cuotas reúnen pagos/vínculos históricos. Paginar en bloques de 500 evita cortes de respuesta, pero no acota el total descargado. | Consultar candidatos por fecha/texto con páginas; resúmenes de capital en servidor; cargar cuotas vigentes con sus pagos necesarios y abrir el historial aparte. Medir con datos de uno, cinco y diez años. |
| Media | Algunas ediciones directas filtran usuario e ID, pero no comparan una revisión del registro. Dos dispositivos pueden sobrescribir cambios del otro. | Control de versión y aviso de conflicto antes de reemplazar una edición. |
| Media | Las cifras se leen mediante varias consultas independientes. Mientras se registra un pago desde otro dispositivo puede verse temporalmente una combinación de estados. | RPC de resumen consistente para los datos que deben representar el mismo instante y actualización explícita posterior a guardar. |
| Antes de abrir a más usuarios | Los tests de aislamiento no cubren todas las tablas, funciones, storage y reglas de cuentas compartidas del proyecto vivo. | Revisar permisos reales con dos usuarios y probar acceso directo a funciones/adjuntos, no solo ocultar botones. Comprobar respaldo/restauración completa. |

No se añaden tablas ni migraciones en este paquete. Las prioridades anteriores requieren una siguiente implementación con pruebas de reintento, concurrencia y carga; no se presentan como solucionadas aquí.

## Recorridos para probar en tu app

Hazlos en datos de prueba o con registros identificables; evita duplicar operaciones reales para comprobar una pantalla.

| Módulo | Recorrido | Resultado esperado |
|---|---|---|
| Cuentas | Crear cuenta con apertura 100, entrada 20 y salida 5. Abrir resumen. | Saldo 115; apertura + entradas − salidas explica la cifra. |
| Cuentas | Mover 10 USD a NIO con importe de destino 366.243. | Origen baja 10; destino sube 366.243 exactos y muestra 366.24. |
| Cuentas | Desactivar/cancelar la confirmación; comprobar sesión expirada en otro intento. | Cancelar no cambia nada; una sesión distinta no reutiliza la confirmación anterior. |
| Tarjetas | Compra 100, devolución 10 y pago 30. | Deuda neta por esos movimientos 60; gasto neto 90, no 60 ni 80. |
| Tarjetas | Añadir flotante 20 y después publicarlo por el flujo existente. | Reserva una sola vez; al publicar queda una compra procesada sin duplicación. |
| Tarjetas | Revisar tasas NIO/USD de una tarjeta sin tasas guardadas y otra con tasa cero. | No aparecen valores deducidos por terminación; cero se conserva. |
| Deudas | Abono con capital 80, interés 10, seguro 5 y otros cargos 5. | Cuenta baja 100; capital pendiente baja 80; costo financiero 20. |
| Deudas | Registrar un abono desde un gasto existente, como caso de prueba separado. | No se vuelve a descontar el dinero por la misma operación. |
| Deudas | Anular el abono desde su historial. | El capital y los pendientes se restauran según sus vínculos; no se suma un ingreso ficticio. |
| Cuotas/cortes | Pago parcial, anulación y corte archivado con tasa cero vinculada. | Recalcular remanentes; archivar no crea un segundo vencimiento. |
| Sesiones | Abrir formulario de deuda, cambiar de usuario y tratar de guardar el formulario anterior. | Se rechaza el formulario anterior, no se crea la deuda bajo el usuario nuevo. |
| Conexión | En entorno de pruebas, simular respuesta perdida al guardar. | Verificar historial antes de repetir. El reintento seguro común sigue pendiente; no darlo por aprobado. |

## Instalación y lectura del resultado

Instala los archivos y ejecuta el análisis/build en tu entorno Flutter antes de publicar. Revisa especialmente las tasas que antes aparecían por defecto. Actualiza Inicio y compara los mismos saldos en cuenta, tarjeta, deuda y exportación.

El resultado de esta revisión es una base mejor protegida y con pruebas reproducibles, con los riesgos restantes documentados. Aún no es una certificación de estabilidad de producción ni una auditoría de toda la aplicación.
