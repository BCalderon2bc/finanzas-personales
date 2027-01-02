class HelpSection {
  const HelpSection(this.title, this.text);
  final String title, text;
}

class HelpArticle {
  const HelpArticle(this.title, this.summary, this.sections);
  final String title, summary;
  final List<HelpSection> sections;
  String get plainText =>
      [summary, ...sections.map((s) => '${s.title}\n${s.text}')].join('\n\n');
}

String normalizeHelpSearch(String value) {
  var result = value.toLowerCase().trim();
  const accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  accents.forEach((from, to) => result = result.replaceAll(from, to));
  return result;
}

bool matchesHelp(HelpArticle article, String query) {
  final haystack = normalizeHelpSearch('${article.title} ${article.plainText}');
  return normalizeHelpSearch(
    query,
  ).split(RegExp(r'\s+')).every(haystack.contains);
}

const helpArticles = <String, HelpArticle>{
  'quick_actions': HelpArticle(
    'Accesos rápidos',
    'Elige los botones que quieres tener a mano en la pantalla principal.',
    [
      HelpSection(
        'Agregar o quitar',
        'Abre Configuración → Personalización → Accesos rápidos. Marca las opciones que quieres mostrar y desmarca las que no utilizas. Mostrar todos, Ocultar todos y Restaurar iniciales cambian esta selección; pulsa Guardar accesos para confirmarla. Ocultar no elimina datos ni cambia permisos.',
      ),
      HelpSection(
        'Orden de cada botón',
        'Arrastra cada fila por su asa o elige Posición en su lista. El orden se aplica a los accesos visibles. Los ocultos conservan su posición para cuando vuelvas a activarlos.',
      ),
      HelpSection(
        'Posición del bloque',
        'En Personalizar Inicio mueve Accesos rápidos al lugar deseado y guarda. También puedes ocultar el bloque completo sin perder la selección de botones. Si todos sus accesos están ocultos, no muestra un bloque vacío.',
      ),
      HelpSection(
        'Guardado y uso',
        'Las preferencias se guardan por usuario en Supabase y se recuperan en otros dispositivos al cargar Inicio. Cada botón abre su módulo; al regresar se actualiza la pantalla principal. Incluye cuentas, movimientos, presupuestos, deudas, tarjetas, reportes y categorías; puedes añadir otros accesos del catálogo.',
      ),
    ],
  ),
  'initial_setup': HelpArticle(
    'Configuración inicial guiada',
    'Registra o revisa tu punto de partida sin convertir saldos iniciales en ingresos ni duplicar compras o pagos.',
    [
      HelpSection(
        'Dónde y cómo continuar',
        'Abre Configuración → Configuración inicial guiada. El recorrido tiene cinco pasos: fecha de referencia, cuentas, tarjetas, préstamos y revisión. El avance se guarda por usuario en este dispositivo. Abrir un módulo no marca el paso: confirma cuando hayas revisado o si no necesitas registrarlo.',
      ),
      HelpSection(
        'Cuentas y efectivo',
        'El saldo inicial es lo que tenías al comenzar. No es un ingreso y no debes repetirlo como depósito. Si reconstruyes movimientos anteriores usa el saldo de antes de ellos; si ya tienes registros revísalos antes de crear otros.',
      ),
      HelpSection(
        'Tarjetas y deudas',
        'El límite no es ingreso, la deuda inicial no es compra nueva y un corte no añade deuda por sí mismo. Para un préstamo anterior usa el capital pendiente al inicio, o el capital original junto con todos sus pagos anteriores; no mezcles ambas formas. Intereses y comisiones van separados del capital.',
      ),
      HelpSection(
        'Fecha y revisión',
        'La fecha solo orienta el recorrido; no modifica registros ni sus fechas. Cambiarla reinicia las casillas de revisión, conservando todos los datos financieros. Finalizar confirma tu revisión, sin conciliar ni certificar importes. Puedes reabrirlo, especialmente al cambiar de dispositivo.',
      ),
    ],
  ),
  'attachments': HelpArticle(
    'Adjuntos',
    'Encuentra tus comprobantes y documentos, revisa su tamaño y administra los archivos accesibles desde Configuración → Avisos y datos → Adjuntos.',
    [
      HelpSection(
        'Buscar y ordenar',
        'Busca por nombre, concepto o cuenta. Filtra por módulo y tipo: imágenes, PDF o documentos. El orden inicial es más recientes primero; también puedes ordenar por tamaño. Se cargan 25 resultados por página, mientras los totales abarcan todos los resultados del filtro.',
      ),
      HelpSection(
        'Previsualizar y descargar',
        'Toca un archivo o Previsualizar para abrir imágenes, PDF, TXT y formatos compatibles de Word y Excel. Algunos formatos solo permiten descarga. Los contenidos se descargan únicamente al abrirlos, sin cargar todas las imágenes al entrar.',
      ),
      HelpSection(
        'Eliminar',
        'Eliminar pide confirmación y borra permanentemente el archivo mediante Storage. Se conserva el movimiento, nota o estado de cuenta. La eliminación afecta a quienes comparten el archivo y no se puede deshacer. Solo lectura indica que el permiso o el estado del registro impide quitarlo.',
      ),
      HelpSection(
        'Espacio y permisos',
        'Los totales incluyen solo archivos accesibles de movimientos, tarjetas, deudas, préstamos y cuentas con personas, incluidas sus notas. No representan la cuota total del proyecto ni incluyen archivos de otros usuarios sin compartir. Si falta el tamaño en los metadatos, el espacio se indica como parcial. Los archivos sin registro accesible no se muestran; los archivos privados no se hacen públicos.',
      ),
    ],
  ),
  'username_login': HelpArticle(
    'Acceso con nombre de usuario',
    'Activa un identificador único como alternativa al correo para entrar a tu cuenta.',
    [
      HelpSection(
        'Define tu usuario',
        'Ve a Configuración → Cuenta y ayuda → Acceso con nombre de usuario. Es distinto del nombre del perfil. Usa de 3 a 30 caracteres: empieza con letra a-z, sin tildes, y continúa con letras, números o guion bajo. No distingue mayúsculas. Si está ocupado, elige otro.',
      ),
      HelpSection(
        'Activa y guarda',
        'Enciende Permitir iniciar sesión con este usuario y guarda. Al cerrar sesión, escribe el usuario en Correo o nombre de usuario y usa la misma contraseña de tu cuenta. El correo sigue funcionando. Crear una cuenta nueva sigue requiriendo correo.',
      ),
      HelpSection(
        'Cambiar o desactivar',
        'Al cambiar el nombre, el anterior deja de identificar tu cuenta. Desactivar conserva el nombre reservado, sin cerrar sesiones abiertas; podrás entrar por correo. Un cambio de correo no exige volver a configurar el usuario, porque identifica tu cuenta y no guarda una copia del correo.',
      ),
      HelpSection(
        'Privacidad e intentos',
        'La app no consulta públicamente qué correo pertenece al usuario. El servidor comprueba la contraseña con Supabase y devuelve la sesión, no el correo asociado. Hay límites de intentos por usuario y origen; si se alcanza el límite espera 15 minutos o entra por correo. Usuario desconocido, desactivado y contraseña incorrecta tienen el mismo mensaje.',
      ),
      HelpSection(
        'Si no funciona',
        'El administrador debe instalar el SQL y desplegar la función username-login. Mientras tanto, usa el correo. El correo también sigue siendo necesario para confirmaciones y recuperación de la cuenta. Esta opción no elimina la contraseña ni activa inicio biométrico.',
      ),
    ],
  ),
  'appearance': HelpArticle(
    'Apariencia y movimiento',
    'Elige cómo se ve y se mueve Mi Billete en este dispositivo.',
    [
      HelpSection(
        'Diseño coherente en PC y móvil',
        'Los títulos, importes y detalles usan una escala común. Los márgenes siguen espacios de 8, 16, 24 y 32 píxeles, con 4 píxeles para detalles relacionados. Se conservan la fuente y el tamaño de letra que elegiste, además de la accesibilidad del dispositivo. Las filas de resúmenes distribuyen sus importes debajo del texto cuando falta espacio.',
      ),
      HelpSection(
        'Imágenes completas',
        'Las tarjetas conservan su proporción y se muestran completas y centradas. En celular la imagen tiene más espacio; el nombre impreso y la terminación se mantienen en el diseño, sin repetir el titular arriba. El producto aparece centrado. Los adjuntos se previsualizan sin recortes y pueden ampliarse desde su visor.',
      ),
      HelpSection(
        'Colores y lectura',
        'Escoge un tema, fuente y tamaño. Se conservan los colores de estado: verde para completado, rojo para revisar y tonos neutros para histórico. Los colores personales se aplican a los elementos de la app.',
      ),
      HelpSection(
        'Animaciones suaves',
        'En Configuración → Personalización → Apariencia puedes activarlas o desactivarlas. Son transiciones breves de pantalla, apertura de formularios y filtros, y respuesta al tocar tarjetas. Si el dispositivo pide reducir el movimiento, esa preferencia tiene prioridad.',
      ),
      HelpSection(
        'Importes y velocidad',
        'Los montos aparecen completos desde el principio. Las animaciones no recorren valores de cero al saldo, no sincronizan datos ni retrasan el guardado. Los historiales no se animan fila por fila.',
      ),
      HelpSection(
        'Preferencia local',
        'El cambio se guarda en este navegador o dispositivo. Restaurar apariencia predeterminada recupera tema, fuente, tamaño, controles y animaciones iniciales; la preferencia de accesibilidad del dispositivo sigue teniendo prioridad.',
      ),
    ],
  ),
  "start": HelpArticle(
    "Empieza con tus datos",
    "Configura tu moneda y registra tu situación antes de usar los resúmenes.",
    [
      HelpSection(
        "1. Configura la app",
        "Si aparece el inicio guiado, elige tu moneda de consulta, la tasa en córdobas por dólar y tu primera cuenta. Las categorías sugeridas son opcionales.",
      ),
      HelpSection(
        "2. Registra lo que ya tenías",
        "Crea cada cuenta en su moneda real y escribe el saldo anterior al primer movimiento que ingresarás. Registra por separado las tarjetas, las deudas que tienes y el dinero que te deben.",
      ),
      HelpSection(
        "3. Prueba y revisa",
        "En Movimientos → ? puedes practicar sin guardar datos reales. Después registra un movimiento real y compara el saldo con el banco o el efectivo.",
      ),
      HelpSection(
        "Evita duplicados",
        "Una compra, un abono o un cobro que ya aplicó su módulo no necesita otro registro manual para producir el mismo efecto.",
      ),
    ],
  ),
  "dashboard": HelpArticle(
    "Inicio y sus resúmenes",
    "Distingue los análisis del período, los saldos actuales y las gráficas con mes propio.",
    [
      HelpSection(
        "Saldo registrado y cambio de moneda",
        "El resumen, el diálogo de cuentas con saldo y su desglose por partida usan el mismo saldo visible a dos decimales que Cuentas y efectivo. Al cambiar moneda se convierte ese saldo visible por cuenta y se redondea el resultado a dos decimales; el total suma esas filas. Así un saldo que se muestra como cero en su moneda original no reaparece como un negativo por una fracción de centavo convertida. Los negativos reales se mantienen. Los importes exactos de hasta seis decimales siguen guardados y disponibles para cálculos y conciliación; esta regla es de presentación y no modifica movimientos, pagos ni saldos iniciales.",
      ),
      HelpSection(
        "Leer importes con comodidad",
        "Los importes de los resúmenes tienen más tamaño y peso que sus etiquetas. Las filas ya no reducen el texto automáticamente al modo denso. Se revisaron los tamaños pequeños de cuentas, efectivo, tarjetas, deudas, notas, diálogos, menú y gráficas. Para ampliar o reducir a tu gusto, ve a Configuración → Apariencia → Tamaño de letra; se conserva tu elección y el aumento de accesibilidad del dispositivo. Las fechas de los ejes se muestran con menos etiquetas cuando falta espacio: toca la gráfica para consultar el detalle exacto.",
      ),
      HelpSection(
        "Cinco tarjetas nuevas para decidir desde Inicio",
        "Qué tarjeta debo pagar primero ordena mínimos vencidos, cortes por revisar y siguientes vencimientos; el mínimo no se suma de nuevo al total del corte. La bonificación usa la fecha y el estado registrados: confirma las condiciones con el banco. Mis gastos más grandes reúne cinco compras del mes actual, excluye pagos y retiros de tarjeta y convierte con la tasa del movimiento o la general; toca una para ver el original. Cuánto dinero está por entrar muestra capital pendiente de Préstamos por cobrar en su moneda, separado en vencido, próximos 30 días, sin fecha y posterior: no se suma al disponible. Mis gastos fijos están cambiando compara los dos últimos pagos vinculados de cada servicio en la misma moneda, hasta 24 meses; usa Vincular un pago real para asociar un gasto existente al servicio y mes sin crear otro movimiento. Los extras también pueden explicar el aumento. Lo que necesita atención reúne vencidos, próximos siete días y revisiones: un aviso no confirma un error ni una cuenta sin conciliar confirma una diferencia. Si todo está al día se reduce a una línea. Los cinco se agregan al final; ordénalos u ocúltalos en Personalizar Inicio. Si quieres evitar repetir Pendientes por revisar, puedes ocultar ese bloque anterior.",
      ),
      HelpSection(
        "Resúmenes compactos de Inicio",
        "Hasta tu próximo ingreso reutiliza el disponible de cuentas activas en su moneda original, descuenta reservas de metas y compromisos y no suma el ingreso previsto. Si falta una fecha o importes, pide configurarlos y avisa que la cifra es parcial. Qué cambió compara el mes actual con los mismos días del anterior. Pendientes por revisar enlaza cuentas sin conciliación coincidente y los avisos de movimientos del mes actual. Los resúmenes de Inicio con selector de moneda se abren en USD por defecto; puedes cambiar a C\$ y actualizar sin perder esa elección mientras sigues en la pantalla. Son opcionales: se añaden al final y puedes ocultarlos o moverlos en Personalizar Inicio. No usan el rango histórico de arriba cuando indican situación actual.",
      ),
      HelpSection(
        "Menú lateral",
        "Las cabeceras en mayúsculas agrupan opciones y se expanden al tocarlas. Los accesos aparecen debajo, con sangría y una línea vertical. Abre un acceso para entrar a su pantalla. Configuración es un acceso independiente al final; allí puedes ocultar módulos. En Análisis, Estadísticas y Reportes aparecen primero.",
      ),
      HelpSection(
        "1. Elige fechas y moneda",
        "Las fechas de arriba afectan los paneles que indican ese período. Los saldos actuales y la comparación de tarjetas describen la situación actual. Las gráficas semanales tienen su propio selector de mes y moneda.",
      ),
      HelpSection(
        "2. Interpreta el resultado",
        "Así van tus finanzas usa ingresos y gastos de cuentas y efectivo. Los pagos y recuperaciones de capital tienen efectos de dinero y deuda distintos del consumo: revisa el detalle y la descripción de cada gráfica antes de comparar cifras.",
      ),
      HelpSection(
        "3. Abre el detalle",
        "Toca una barra para revisar sus movimientos. Las distribuciones por categoría y tarjeta presentan los importes en la moneda de consulta; los detalles conservan la moneda original. Actividad reciente también conserva la moneda original.",
      ),
      HelpSection(
        "4. Organiza Inicio",
        "Ve a Configuración → Personalizar Inicio. Arrastra una sección o elige su posición y guarda. Así van tus finanzas puede ordenarse u ocultarse por separado de las gráficas.",
      ),
      HelpSection(
        "Si un bloque no aparece",
        "Comprueba si lo ocultaste, si hay datos para las fechas elegidas y si su gráfica tiene otro mes seleccionado. Actualiza antes de volver a registrar una operación.",
      ),
    ],
  ),
  "accounts": HelpArticle(
    "Cuentas y efectivo",
    "Cada cuenta representa dinero disponible en una moneda concreta.",
    [
      HelpSection(
        "1. Crea una cuenta",
        "Usa una cuenta para cada banco, efectivo o billetera y moneda. El saldo inicial corresponde al dinero anterior al historial, no a un ingreso nuevo. Puedes introducir hasta seis decimales: se conservan aunque el saldo visible se redondee a dos.",
      ),
      HelpSection(
        "2. Revisa las entradas y salidas",
        "El saldo incorpora apertura, movimientos, transferencias y pagos vinculados a esa cuenta. Las operaciones anuladas no deben seguir afectándolo.",
      ),
      HelpSection(
        "Movimientos del mes de la cuenta",
        "Debajo de los datos de la cuenta encontrarás sus movimientos del mes actual, con selector de mes y año. Entradas, salidas y diferencia usan el mes completo y la moneda de esa cuenta, incluyendo transferencias y pagos vinculados. Una transferencia recibida usa el importe que llegó a esa cuenta. La lista carga 25 registros por vez; toca uno para consultar el detalle y sus comprobantes. Cargar más no cambia el alcance de los totales. Ver historial completo abre Movimientos con esa cuenta seleccionada.",
      ),
      HelpSection(
        "3. Compara con el banco",
        "Abre Conciliar saldo desde la cuenta. Usa la misma fecha de referencia y cuenta los movimientos que ya aparecen en el banco.",
      ),
      HelpSection(
        "4. Desglose de efectivo",
        "Al seleccionar efectivo verás un resumen compacto con saldo, moneda, apertura y variación. Debajo aparece Desglose de efectivo con tarjetas por denominación. Muestra la fecha, total, billetes y monedas del último conteo guardado y su diferencia con el saldo actual. Pulsa Contar efectivo o Actualizar conteo para revisarlo. Los movimientos no actualizan las cantidades físicas; un saldo igual tampoco garantiza las mismas denominaciones.",
      ),
      HelpSection(
        "Datos para compartir",
        "Copiar número, titular o IBAN solo copia instrucciones para recibir dinero. Revisa los datos y la moneda antes de enviarlos.",
      ),
    ],
  ),
  "movements": HelpArticle(
    "Movimientos",
    "Registra y encuentra ingresos, gastos y transferencias sin duplicar pagos de otros módulos.",
    [
      HelpSection(
        "Cabecera sencilla y más opciones",
        "Arriba aparecen regresar, el título, ayuda y actualizar. Debajo de Filtros encontrarás Más opciones: importar, reglas, registros sin conexión, revisión de movimientos, registro rápido y categorías.",
      ),
      HelpSection(
        "1. Elige el tipo correcto",
        "Ingreso: entrada de dinero. Gasto: salida por consumo. Transferencia: paso entre tus propias cuentas. Los pagos de tarjetas, abonos y cobros asociados se administran desde su módulo de origen.",
      ),
      HelpSection(
        "2. Usa los filtros",
        "Selecciona fechas, cuenta, tipo o texto y carga más registros cuando lo necesites. La fecha efectiva determina el período; la fecha de creación indica cuándo ingresaste el registro. El orden mostrado depende de la vista.",
      ),
      HelpSection(
        "3. Revisa antes de guardar",
        "El monto usa la moneda de la cuenta. En transferencias entre monedas revisa también el destino, la tasa y lo recibido. Una comisión bancaria se registra como gasto aparte.",
      ),
      HelpSection(
        "Editar o eliminar",
        "Abre el registro para ver sus acciones. Si está conciliado, retira primero esa conciliación. Una operación de otro módulo puede requerir corregirse allí.",
      ),
      HelpSection(
        "Practica primero",
        "En ? → Practicar con datos de ejemplo puedes crear y editar una simulación. Al salir se descarta y no afecta tus cuentas.",
      ),
    ],
  ),
  "card_tools": HelpArticle(
    "Revisar y organizar tarjetas",
    "Encuentra pagos sin aplicar, organiza cortes, anticipa el fin de cuotas, revisa cargos recurrentes, completa recibos y consulta condiciones anteriores.",
    [
      HelpSection(
        "Dónde entrar",
        "Ve a Tarjetas, selecciona una y pulsa Revisar y organizar, junto a Resumen de la tarjeta. El selector muestra seis tareas. Solo se consulta la tarea abierta, en páginas de 25; Cargar 25 más continúa sin descargar todo. Los importes conservan su moneda. Elige un mes o quita el filtro cuando esté disponible.",
      ),
      HelpSection(
        "Pagos sin aplicar al corte",
        "Estos pagos ya redujeron la deuda: no son nuevos pagos pendientes. Un pago vinculado a un corte no anulado, incluso archivado, queda fuera. Un vínculo a un corte anulado vuelve a revisión. Aplicar al corte enlaza el pago completo, no crea otro movimiento ni descuenta otra vez. Elige un corte vigente de la misma tarjeta y moneda. Si tiene asignaciones a cuotas de otro corte o sin corte, revísalas antes: el sistema rechaza vincularlo de forma incompatible. Si ya se guardó el mismo vínculo, repetirlo no lo duplica. Cortes y pagos permite revisar el detalle completo.",
      ),
      HelpSection(
        "Compras y fechas de corte",
        "Distingue la fecha original de compra de la fecha en que el banco la contabilizó. Organizar fechas y concepto permite guardar la contabilización y elegir el corte que confirmaste en el estado de cuenta. Sin confirmación se calcula una referencia con el día de corte; cerca del corte puede diferir del banco. Si no hay condiciones históricas guardadas, lo avisa y usa el día actual solo como referencia. Un corte anulado deja un aviso para revisar el vínculo. Estas opciones no modifican el importe ni la fecha financiera original.",
      ),
      HelpSection(
        "Cuotas que están por terminar",
        "Muestra planes no anulados con hasta tres cuotas pendientes según sus asignaciones. Separa el total pendiente, próxima cuota, última fecha programada y cuota mensual de referencia. Las cuotas históricas pagadas y archivadas no se vuelven a contar; anular un pago vuelve a dejar pendiente su importe. Una cuota incluida en un corte no se da por pagada si aún falta conciliar el plan. Completar el plan libera un compromiso futuro, no aumenta ahora el disponible ni mueve dinero automáticamente.",
      ),
      HelpSection(
        "Cargos recurrentes y posibles cobros repetidos",
        "Compara hasta 12 meses de compras reales, con mismo concepto y moneda. Dos cobros separados entre 20 y 45 días sugieren una recurrencia, sin confirmarla. Organizar permite indicar un concepto recurrente, o borrarlo para quitar la marca. Usa el mismo nombre en los cobros del mismo servicio. Ver cobros muestra sus movimientos, importes originales y posibles repeticiones cercanas: mismo concepto, moneda e importe en tres días. Un importe mayor puede corresponder a extras; revisa el recibo antes de asumir una subida de tarifa. Se excluyen retiros y financiamiento por cobrar de estas sugerencias.",
      ),
      HelpSection(
        "Comprobantes por completar",
        "Lista compras sin adjuntos en el mes elegido, o en todo el historial al quitar el filtro. Toca Añadir comprobante para usar el lector y adjuntador existente. Al cerrar se actualiza la lista y desaparecen las compras que ya tienen archivo. Consultar la lista no descarga recibos.",
      ),
      HelpSection(
        "Historial de límite y condiciones",
        "La instalación guarda una instantánea inicial conocida desde ese momento. Después se registran automáticamente cambios de límite, moneda del límite, tasas anuales por moneda, membresía anual configurada, días de corte y pago, porcentaje mínimo y tasa del límite, con antes y después. Cambiar solo el nombre no añade un cambio de condiciones. La membresía configurada es una referencia: no crea el cargo. El historial es de lectura y no reconstruye condiciones anteriores a su instalación ni convierte movimientos antiguos con tasas nuevas.",
      ),
    ],
  ),
  "cards": HelpArticle(
    "Tarjetas de crédito",
    "Controla la deuda por moneda y el uso del límite compartido.",
    [
      HelpSection(
        "Nombre y terminación sobre el diseño",
        "Los seis diseños personalizados (Avanz Visa Gold, BAC American Express Clásica, BAC PriceSmart Clásica American Express, BAC GasCard Visa, Ficohsa Cash Back Clásica y LAFISE Mastercard Gold) muestran encima de la imagen el Nombre guardado y los últimos cuatro dígitos de la referencia, con el resto enmascarado. El color y la posición se adaptan al producto; Avanz mantiene los grupos verticales. No aparecen vencimientos ni códigos de seguridad. Si quieres cambiar el texto, edita Nombre y referencia de la tarjeta. En Personalizar tarjeta elige el producto correcto; LAFISE de la foto corresponde a Mastercard Gold. La previsualización y el tarjetero usan la misma representación. Es solo presentación: no guarda una fotografía personalizada ni modifica saldos o pagos. Las etiquetas exteriores y el lector de pantalla conservan nombre y terminación legibles.",
      ),
      HelpSection(
        'Intereses y cargos',
        'La tarjeta muestra solo los totales del mes actual en dólares y córdobas. Ver detalle abre la pantalla con tarjeta o todas, mes/año, categorías y movimientos. No incluye compras ni pagos.',
      ),
      HelpSection(
        "Revisar y organizar",
        "El botón del detalle abre pagos sin aplicar al corte, compras/contabilización, cuotas por terminar, cargos recurrentes, comprobantes faltantes e historial de condiciones. Cada tarea tiene filtros y consulta paginada, con ayuda propia. La membresía anual configurada se edita en la tarjeta: no equivale a un cargo registrado.",
      ),
      HelpSection(
        "Comparar el costo de mantener tarjetas",
        "Despliega Comparar intereses, seguros y membresías por año. Separa intereses, seguros, membresías o anualidades y otras comisiones, con totales por moneda y comparación con los mismos días del año anterior. Los importes son cargos registrados, no aplicación de pagos. Para identificar una membresía, registra o edita un movimiento de tipo Comisión y elige Clase de comisión: Membresía o anualidad. Los cargos antiguos sin esa clasificación quedan en otras comisiones; no se deduce por descripción. Las comisiones de retiros excluyen su capital.",
      ),
      HelpSection(
        "1. Configura la tarjeta",
        "Indica banco, referencia, límite, tasas anuales por moneda y fechas. Las tasas salen de lo que guardes en esa tarjeta; su terminación no permite deducirlas. Cero es una tasa válida; sin configurar no equivale a cero. La deuda inicial es lo que debías antes del historial: no repitas compras que ya existen.",
      ),
      HelpSection(
        "2. Distingue los movimientos",
        "Compras, intereses y cargos aumentan la deuda. Pagos y devoluciones la reducen. Una devolución corrige el gasto; no debe contarse además como otro ingreso por el mismo concepto.",
      ),
      HelpSection(
        "3. Flotantes y procesados",
        "Un flotante retiene disponible. Cuando el banco publica la compra, pásalo a procesado. Si ya la registraste, libera el flotante para evitar duplicarla.",
      ),
      HelpSection(
        "4. Paga desde una cuenta",
        "Comprueba moneda de la deuda, cuenta que paga, monto y tasa si las monedas son distintas. Vincular el pago a un corte o cuota clasifica ese mismo pago.",
      ),
      HelpSection(
        "Intereses y cargos de una tarjeta",
        "Selecciona la tarjeta y abre Resumen de la tarjeta. Intereses y cargos muestra los intereses registrados de este mes, este año y todo el historial hasta hoy. En Desglose del período elige mes, año, historial o Personalizar fechas para ver también seguros y comisiones. Ambas monedas se muestran por separado; el selector permite ver solo USD o NIO. Toca cualquier importe para abrir los movimientos que lo forman, ordenados del más reciente al más antiguo; Cargar 25 más continúa sin descargar todo el historial. En retiros solo la comisión es costo, no el capital. Los pagos y devoluciones quedan fuera: no se atribuyen automáticamente a intereses. Se trata de cargos registrados, no de intereses efectivamente pagados; tampoco reconstruye los intereses anteriores al historial que estén mezclados en el saldo inicial.",
      ),
      HelpSection(
        "Bonificables pendientes",
        "En el mismo bloque se muestran las reservas actuales, separadas de los intereses cobrados y sin depender del período elegido. Incluyen cortes archivados pendientes; excluyen anulados, bonificados o ya registrados. Al tocar el importe se listan los cortes que lo forman. Si los datos cambiaron desde que abriste el resumen, el detalle avisa que debes actualizarlo.",
      ),
      HelpSection(
        "Si no se confirma un pago",
        "Si se interrumpe la respuesta, abre Pagos por confirmar en la barra de Tarjetas o vuelve a Pagar. Reintentar mismo pago recupera la solicitud original sin crear otro pago. Cancelar solicitud comprueba en el servidor si ya se guardó: si existe, se conserva. Ahora no deja la solicitud pendiente. Si tenía comprobante, revisa el historial y adjúntalo allí si falta. La recuperación pertenece al usuario y a este navegador o dispositivo; no borres sus datos mientras haya solicitudes pendientes.",
      ),
      HelpSection(
        "Retiro de efectivo y disponible",
        "Separa el efectivo recibido, la deuda generada y la comisión. La tasa del límite estima el disponible compartido; no cambia la moneda ni las tasas históricas de los movimientos.",
      ),
    ],
  ),
  "zero": HelpArticle(
    "Planes tasa cero",
    "Distribuye una compra en cuotas respetando la deuda que ya está registrada.",
    [
      HelpSection(
        "1. Elige cómo entra el plan",
        "Compra nueva registra la compra completa. Ya incluido describe una compra existente. No incluido incorpora lo pendiente según el modo que explique el formulario.",
      ),
      HelpSection(
        "2. Comprueba las cuotas",
        "Usa monto original, moneda, total de cuotas, cuotas históricas pagadas y fecha. No escribas solo lo pendiente como si fuera el monto original.",
      ),
      HelpSection(
        "3. Vincula pagos existentes",
        "Asignar un pago a una cuota no crea otra salida de la cuenta. Revisa la asignación al corte si corresponde. Si se pierde la respuesta al pagar o vincular, usa Pagos por confirmar en la barra de Planes tasa cero: recupera la misma solicitud, incluso después de recargar la app. Cancelar solicitud no anula un pago ya registrado.",
      ),
      HelpSection(
        "Cuotas por revisar en Inicio",
        "Próximos pagos muestra cuotas pendientes vencidas o de los próximos 7 días que no estén vinculadas a un corte no anulado. Archivar el corte conserva el vínculo y no vuelve a mostrar la cuota como vencimiento aparte. Si anulas el corte o quitas el vínculo, vuelve a revisarse. Haber pagado la tarjeta no asigna automáticamente el pago a una cuota sin vínculo: comprueba el pago o el corte antes de registrar otro abono.",
      ),
      HelpSection(
        "Cuando corriges",
        "Un pago anulado deja de cubrir sus cuotas. Los planes anulados se consultan aparte y no representan deuda vigente. Las cuotas retiradas al reducir un plan no participan en su saldo ni en Próximos pagos.",
      ),
    ],
  ),
  "statements": HelpArticle(
    "Cortes y mínimos de tarjetas",
    "Registra el estado de cuenta y explica lo que falta cubrir.",
    [
      HelpSection(
        "1. Copia el estado del banco",
        "Selecciona tarjeta y moneda. Revisa corte, vencimiento, saldo, mínimo e importes bonificables cuando apliquen. Registrar un corte no crea otra compra.",
      ),
      HelpSection(
        "2. Aplica un pago",
        "Vincula el pago existente al corte correcto. No crees un segundo pago para representar la misma aplicación.",
      ),
      HelpSection(
        "3. Registra reversiones",
        "Una devolución de anualidad o comisión es un reembolso. Si reduce saldo o mínimo del corte, indica esa distribución según lo aplicado por el banco.",
      ),
      HelpSection(
        "4. Consulta cortes anteriores",
        "En Cortes y pagos, pulsa Historial. Filtra por mes y año de la fecha de corte; aparecen los más recientes primero, en bloques de 25. Ver detalle y pagos abre el saldo y mínimo originales, fechas, cargos e intereses informados, intrafinanciamientos, bonificables y su estado, notas, pagos vinculados y reversiones. Archivos del corte abre los documentos originales, incluidos los guardados por separado por moneda. La consulta histórica no permite editar el corte ni quitar vínculos. Los importes quedan separados en USD y NIO; no se convierten ni se suman cargos nuevamente. Lo pagado cuenta solo pagos válidos vinculados. El pendiente se calcula con los vínculos conservados hoy, no es una fotografía del día del cierre. Los pagos anulados y reversiones retiradas se identifican y no reducen el pendiente. Los datos no registrados no se inventan; consulta el documento del banco.",
      ),
      HelpSection(
        "5. Intereses y cargos cobrados",
        "Dentro de cada moneda, abre Intereses y cargos cobrados. Se consultan los movimientos reales de intereses, seguros, membresías, anualidades y otras comisiones, con conceptos, fechas, referencias, comprobantes y total. Filtra por tipo; el total abarca todo el período, aunque solo veas 25 movimientos. Las comisiones por adelantos excluyen el capital retirado. No se suman nuevamente al saldo original ni a lo pagado. El rango va desde el día posterior al corte anterior de la misma tarjeta y moneda hasta el cierre inclusive. Si falta ese corte anterior se propone un mes estimado; usa Ajustar período para copiar las fechas del documento. La selección es por fecha registrada, no un vínculo bancario confirmado. El importe del formulario y los cobros de movimientos se mantienen separados. Los bonificables pendientes del documento no se consideran automáticamente cobrados. Los intereses registrados no equivalen a intereses efectivamente pagados.",
      ),
    ],
  ),
  "card_history": HelpArticle(
    "Historial de tarjeta",
    "Busca compras, pagos, reembolsos y cargos en su moneda original.",
    [
      HelpSection(
        "Desplazarte sin recargar",
        "En el detalle de Tarjetas, el bloque de movimientos conserva su estado mientras subes y bajas por la misma pantalla. Desplazarte no vuelve a descargarlo ni reinicia sus filtros. Se actualiza al pulsar Actualizar, después de registrar/corregir datos o al cambiar de tarjeta. La retención dura mientras esta pantalla permanezca abierta; no guarda una copia permanente del historial.",
      ),
      HelpSection(
        "1. Filtra antes de buscar",
        "Usa moneda, tipo, estado y fechas. Un registro puede haberse ingresado hoy con fecha efectiva anterior; revisa ambas fechas si el orden te sorprende.",
      ),
      HelpSection(
        "2. Comprueba un pago",
        "Al editar un pago verifica tanto lo aplicado a la tarjeta como el débito de la cuenta. Una conversión y los vínculos a cortes o cuotas pueden limitar los cambios.",
      ),
      HelpSection(
        "3. Anulados",
        "Conservan evidencia de la corrección y no afectan la deuda vigente. Eliminar un pago, si la pantalla lo permite, requiere que primero esté anulado.",
      ),
    ],
  ),
  "card_holds": HelpArticle(
    "Compras flotantes",
    "Registra retenciones mientras el banco publica la compra definitiva.",
    [
      HelpSection(
        "1. Registra la retención",
        "Desde la tarjeta agrega descripción, monto, moneda, fecha y la tarjeta que realizó la compra. Adjunta el comprobante si lo necesitas.",
      ),
      HelpSection(
        "2. Cuando el banco la publica",
        "Usa Pasar a procesado y revisa monto final y fecha de publicación. Comprueba después la pestaña Procesados.",
      ),
      HelpSection(
        "Evita dos compras iguales",
        "Si ya registraste la compra definitiva, libera el flotante en vez de procesarlo otra vez.",
      ),
    ],
  ),
  "card_payments": HelpArticle(
    "Hoja de pagos de tarjetas",
    "Revisa los pagos de las tarjetas desde un solo lugar.",
    [
      HelpSection(
        "1. Abre la hoja",
        "Puedes entrar desde Tarjetas o desde el acceso encima de Próximos pagos en Inicio.",
      ),
      HelpSection(
        "2. Comprueba lo seleccionado",
        "Revisa tarjeta, banco, moneda y período que indique la hoja antes de usar sus importes. No confundas mínimo, saldo del corte y deuda actual.",
      ),
      HelpSection(
        "Orden de las tarjetas",
        "La hoja se abre ordenada por banco de A a Z. En Ordenar por puedes elegir Pago más alto al más bajo, Pago más bajo al más alto o Vencimiento más próximo. Al ordenar por importe, elige saldo pendiente del corte o mínimo pendiente y la moneda de comparación, inicialmente USD. La referencia convierte con la tasa general de la app sin cambiar los importes originales de los pagos. Sin tasa o con importes incompletos, esa tarjeta queda al final en ambas direcciones. Los empates se resuelven por banco y referencia. Los filtros de vencimiento siguen aplicándose; cambiar orden o filtros no vuelve a consultar al servidor.",
      ),
      HelpSection(
        "3. Confirma en el banco",
        "Un cálculo o una consulta en la hoja no realiza una transferencia bancaria. Después de pagar, registra o vincula el pago correspondiente en la app.",
      ),
    ],
  ),
  "debts": HelpArticle(
    "Deudas y préstamos",
    "Aquí registras dinero que tú debes, no dinero que te deben a ti.",
    [
      HelpSection(
        "1. Registra la obligación",
        "Indica acreedor, descripción, capital original, moneda y vencimiento. Registrar una deuda por sí solo no añade dinero a una cuenta. Si cambias de sesión con el formulario abierto, ciérralo y ábrelo de nuevo antes de guardar.",
      ),
      HelpSection(
        "2. Abona con desglose",
        "Separa capital, intereses, seguro y otros cargos. Revisa cuenta de salida y fecha. El capital pendiente disminuye solo por el capital de los abonos vigentes. Para reutilizar un gasto pulsa Usar gasto existente; busca concepto, referencia o importe y usa Cargar 50 más para consultar registros anteriores. No se descarga todo el historial al abrir el abono.",
      ),
      HelpSection(
        "3. Programa cuotas",
        "Las cuotas representan compromisos de pago. Sus importes pueden incluir intereses y no se suman otra vez al capital original.",
      ),
      HelpSection(
        "Si se interrumpe el guardado",
        "Abre Pagos por confirmar en la barra de Deudas. Reintentar mismo pago conserva su identidad y recupera el ID si ya estaba registrado. Cancelar solicitud no anula un abono existente; solo cancela una solicitud aún no guardada. Resuelve ese pendiente antes de crear otro. Si falta el comprobante, vuelve a adjuntarlo desde el historial. Si cambió tu sesión, usa el usuario original para resolver su solicitud.",
      ),
      HelpSection(
        "Corregir un abono",
        "Anula el abono desde su historial y registra el correcto. Eliminar abono retira únicamente uno ya anulado; si tiene comprobantes, elimínalos primero desde Comprobantes.",
      ),
    ],
  ),
  "debt_payments": HelpArticle(
    "Historial de abonos",
    "Revisa qué pagaste y corrige un abono sin repetir el débito.",
    [
      HelpSection(
        "1. Revisa el desglose",
        "El total del abono incluye capital, intereses, seguro y otros cargos una sola vez. Solo el capital reduce el principal pendiente. Puedes introducir hasta seis decimales; la vista muestra dos con redondeo habitual y conserva el importe exacto.",
      ),
      HelpSection(
        "2. Si hay un error",
        "Anula el abono e indica el motivo. Comprueba la cuenta y los vínculos a cuotas antes de registrar el reemplazo.",
      ),
      HelpSection(
        "3. Eliminar uno anulado",
        "Pulsa Eliminar abono y confirma. Si tiene archivos, retíralos desde Comprobantes. Los abonos vigentes están protegidos; la eliminación no debe borrar el movimiento bancario asociado.",
      ),
      HelpSection(
        "Si sigue apareciendo",
        "Actualiza el historial. Si la app muestra un error, conserva el mensaje: no repitas el pago para corregir un problema de borrado.",
      ),
    ],
  ),
  "debt_installments": HelpArticle(
    "Cuotas de préstamos",
    "Organiza vencimientos y aplica abonos existentes a cada cuota.",
    [
      HelpSection(
        "1. Revisa el plan",
        "Comprueba monto, moneda y fecha de cada cuota. La suma de cuotas puede diferir del capital por intereses u otros cargos.",
      ),
      HelpSection(
        "2. Vincula un abono",
        "Selecciona un abono vigente de esa deuda. El selector consulta abonos sin cuota en páginas de 50, con búsqueda por referencia o importe. Vincularlo distribuye el pago que ya existe y no genera otro egreso. Mostrar calendarios anteriores consulta el historial solo de ese préstamo al activarlo.",
      ),
      HelpSection(
        "3. Corrige vínculos",
        "Revisa Abonos vinculados antes de registrar otra cuota o pago. Desvincular y anular tienen efectos diferentes: uno cambia la asignación y el otro deja sin efecto el abono.",
      ),
    ],
  ),
  "receivables": HelpArticle(
    "Préstamos por cobrar",
    "Registra lo que prestaste y el dinero que vas recuperando.",
    [
      HelpSection(
        "Cómo van tus cobros",
        "Despliega Resumen de cobros por persona y elige un mes. Muestra capital recuperado del mes y del historial hasta hoy, intereses del mes, pendiente y vencido actual. Agrupa nombres iguales y moneda del préstamo: usa nombres distintos para personas distintas. En pagos entre monedas usa capital aplicado guardado; el interés usa tasa del pago o general. Sin conversión completa, pide revisar. Cargar 25 más consulta otras personas; Ver préstamos de esta persona aplica la búsqueda al listado existente. No inventa cobros de fechas futuras.",
      ),
      HelpSection(
        "1. Registra a quién prestaste",
        "Indica persona, capital, moneda y origen del dinero. Revisa si la operación crea una salida de cuenta o un cargo a tarjeta para no repetirlo manualmente.",
      ),
      HelpSection(
        "2. Registra un cobro",
        "Elige cuenta que recibe, fecha y desglose. Distingue capital recuperado e intereses. Si la moneda es distinta, comprueba la tasa y el capital equivalente aplicado.",
      ),
      HelpSection(
        "3. Comparte el estado",
        "Usa la opción de compartir o exportar disponible y comprueba los importes antes de enviarlos. Puedes adjuntar archivos al crear o editar según la pantalla.",
      ),
      HelpSection(
        "No dupliques la recuperación",
        "Si el módulo ya acredita el dinero a tu cuenta, no registres además otro ingreso por el mismo cobro.",
      ),
    ],
  ),
  "people": HelpArticle(
    "Cuentas con personas",
    "Lleva compras, pagos y saldos anteriores entre tú y otra persona.",
    [
      HelpSection(
        "1. Crea la cuenta personal",
        "Es una cuenta entre dos personas, distinta de una cuenta bancaria. Abre la persona para ver su historial.",
      ),
      HelpSection(
        "2. Lee quién debe",
        "Positivo significa que tú le debes. Negativo significa que esa persona te debe. La pantalla lo expresa con nombres o con Te debe / Le debes.",
      ),
      HelpSection(
        "3. Usa la dirección correcta",
        "Registra quién hizo la compra o el pago y comprueba el efecto antes de guardar. El monto se escribe positivo; la dirección determina el signo.",
      ),
      HelpSection(
        "Monedas y cierres",
        "Los movimientos conservan su moneda y tasa histórica; el saldo del módulo se expresa en córdobas. Un cierre acordado protege los movimientos incluidos.",
      ),
    ],
  ),
  "person_detail": HelpArticle(
    "Detalle de una cuenta personal",
    "Revisa el saldo, los comprobantes y los acuerdos con una persona.",
    [
      HelpSection(
        "1. Comprueba el saldo",
        "La etiqueta indica quién debe. Cada fila muestra su movimiento y el saldo posterior; un registro nuevo puede tener fecha efectiva anterior.",
      ),
      HelpSection(
        "2. Registra o corrige",
        "Usa Nuevo movimiento y elige la dirección. Revisa moneda, tasa y fecha. Los movimientos incluidos en un cierre pueden estar protegidos.",
      ),
      HelpSection(
        "3. Comparte o acuerda",
        "Exporta el estado y revisa los nombres y alternativas de pago. Un cierre guarda una revisión acordada del saldo.",
      ),
      HelpSection(
        "Leer notas compartidas",
        "El panel Notas muestra un extracto con más espacio y contraste. Toca la tarjeta o Leer nota completa para abrir una vista de lectura: conserva saltos de línea, permite seleccionar y copiar texto, desplazar notas largas y ampliar o reducir la letra. En móvil se abre a pantalla completa. Leer no modifica la nota. Editar nota y Ver adjuntos usan los permisos existentes; el menú de tres puntos conserva Editar y Eliminar.",
      ),
      HelpSection(
        "Pagos en otra moneda",
        "Compara el equivalente aplicado con el saldo exacto. La presentación a dos decimales puede dejar una diferencia pequeña; revisa el saldo posterior y el desglose antes de dar la cuenta por saldada.",
      ),
    ],
  ),
  "recurring": HelpArticle(
    "Gastos mensuales y suscripciones",
    "Planifica tus servicios y distingue previsión de movimiento contable.",
    [
      HelpSection(
        "1. Elige el mes",
        "Consulta pendientes y pagados del mes seleccionado. Usa los filtros para incluir servicios pausados o fuera del mes cuando quieras revisarlos.",
      ),
      HelpSection(
        "2. Registra la previsión",
        "Indica nombre, monto previsto, moneda, vencimiento y vigencia. Si corresponde, usa el descuento o ajuste para representar tu parte del gasto y revisa el desglose.",
      ),
      HelpSection(
        "3. Marca y registra",
        "Marcar un servicio como pagado sirve para su seguimiento. Registra el gasto real en Movimientos cuando corresponda; evita duplicar un movimiento ya creado o vinculado.",
      ),
      HelpSection(
        "Gastos variables",
        "Actualizar acumulado guarda el total que llevas en ese mes. No escribas solo el incremento si el campo pide el acumulado.",
      ),
    ],
  ),
  "budgets": HelpArticle(
    "Presupuestos",
    "Compara el gasto neto de una categoría con el límite que planificaste.",
    [
      HelpSection(
        "1. Selecciona el período",
        "Revisa el mes y las fechas de vigencia que muestre el presupuesto antes de interpretar el gasto.",
      ),
      HelpSection(
        "2. Define el límite",
        "Elige categoría, moneda y monto. Crear o editar un presupuesto no mueve dinero de ninguna cuenta.",
      ),
      HelpSection(
        "3. Revisa el disponible",
        "Disponible = límite menos gasto neto incluido. Las devoluciones reducen ese gasto. Respeta la moneda y abre el detalle para saber qué movimientos participan.",
      ),
    ],
  ),
  "categories": HelpArticle(
    "Categorías",
    "Organiza tus ingresos y gastos para encontrar y comparar consumos.",
    [
      HelpSection(
        "Dónde están y cómo guardar",
        "Ve a Configuración → Organización y mantenimiento → Categorías. Al abrir, Estado comienza en Activas. Puedes elegir Todas o Inactivas; actualizar conserva el filtro mientras sigas en la pantalla. Crear y Editar abren el formulario de nombre, icono y color. El tipo de una categoría existente se conserva para no reclasificar el historial. Los nombres duplicados del mismo tipo se señalan en el formulario. Guardar confirma el registro del usuario que abrió el diálogo; si cambia la sesión pide abrirlo de nuevo. Desactivar conserva sus movimientos.",
      ),
      HelpSection(
        "1. Crea una categoría",
        "Elige nombre y tipo de ingreso o gasto. Usa nombres que te permitan clasificar el mismo concepto de forma consistente.",
      ),
      HelpSection(
        "2. Clasifica movimientos",
        "Asigna la categoría correcta al registrar o editar. Sin categoría reúne registros que aún no tienen una asignación.",
      ),
      HelpSection(
        "3. Revisa antes de eliminar",
        "Comprueba los registros asociados y las restricciones que indique la pantalla. Un presupuesto y una categoría no son el mismo registro.",
      ),
    ],
  ),
  "reports": HelpArticle(
    "Reportes y archivos",
    "Prepara un reporte, revisa su alcance y después descárgalo o compártelo.",
    [
      HelpSection(
        "1. Selecciona el alcance",
        "Elige tipo, fechas y moneda. En Filtros, Orden por fecha permite Más recientes primero (predeterminado) o Más antiguos primero. Se aplica por igual a PDF y Excel. Las tablas sin fecha conservan su agrupación. Según el reporte puedes seleccionar cuenta, tarjeta o persona; comprueba si muestra actividad del período o saldos acumulados.",
      ),
      HelpSection(
        "2. Prepara y revisa",
        "Pulsa Preparar reportes y espera a que aparezcan los archivos. Revisa las cabeceras, el orden, la moneda, los totales y el desglose. Cambiar Orden por fecha invalida los archivos preparados: pulsa Preparar reportes otra vez. Los saldos por fila conservan el saldo después de su operación; el orden visual no recalcula los movimientos. Preparar un archivo no registra pagos.",
      ),
      HelpSection(
        "3. Descarga o comparte",
        "Elige PDF o Excel según lo disponible. Si el navegador no permite compartir archivos, descárgalos y compártelos desde tu dispositivo. Cancelar el diálogo de compartir no envía nada.",
      ),
      HelpSection(
        "Cómo interpretar los importes",
        "Las transferencias internas no son consumo. Los pagos de tarjeta no vuelven a contar la compra como gasto. El capital de préstamos se distingue de intereses y cargos. Los retiros de tarjeta separan efectivo, deuda y comisión.",
      ),
      HelpSection(
        "Estados con personas",
        "Comprueba quién paga y quién recibe, el saldo en córdobas y la alternativa en dólares con la tasa elegida. Los movimientos conservan sus tasas históricas.",
      ),
    ],
  ),
  "settings": HelpArticle(
    "Configuración",
    "Acceso inicial compacto y ajustes por secciones. En PC se apilan en dos columnas independientes; en móvil, en una columna. Incluye Personalización, Finanzas, Organización y mantenimiento, Avisos y datos, y Cuenta y ayuda.",
    [
      HelpSection(
        'Accesos rápidos',
        'En Personalización → Accesos rápidos activa o quita botones y cambia el orden de cada uno. La posición del bloque completo se cambia en Personalizar Inicio. Guarda los cambios en ambas pantallas.',
      ),
      HelpSection(
        'Primeros pasos',
        'El acceso superior Configuración inicial guiada te lleva por cuentas, tarjetas y deudas usando los formularios existentes. Puedes retomarla sin volver a registrar los datos que ya tienes.',
      ),
      HelpSection(
        'Adjuntos',
        'En Avisos y datos → Adjuntos puedes consultar comprobantes y documentos de tus módulos y cuentas compartidas accesibles. Busca por nombre, concepto o cuenta, filtra por módulo y tipo y ordena por fecha o tamaño. Previsualiza antes de eliminar; el archivo se borra permanentemente y el registro financiero se conserva. Los totales corresponden a archivos accesibles, no a toda la cuota del proyecto.',
      ),
      HelpSection(
        "Acceso alternativo",
        "En Cuenta y ayuda → Acceso con nombre de usuario puedes guardar y activar un usuario único. No sustituye el correo ni cambia tu contraseña. Configurarlo es opcional.",
      ),
      HelpSection(
        "Organización y mantenimiento",
        "Aquí están Categorías, Reglas de categoría, Importar archivo, Pendientes de sincronizar e Historial de cambios. Se retiraron del menú lateral para simplificarlo; sus pantallas, datos y permisos se conservan. Se puede llegar a estos botones aunque antes hubieras ocultado su acceso lateral. La personalización del menú afecta solo las opciones que siguen en él.",
      ),
      HelpSection(
        "Barras superiores en celular",
        "Los títulos admiten hasta dos líneas. Si hay tres o más acciones, aparecen en una fila separada para dejar espacio al nombre; desliza esa fila lateralmente si no cabe completa. Las pestañas conservan su lugar y tienen más contraste. Ayuda y Actualizar siguen disponibles, sin cambiar sus funciones.",
      ),
      HelpSection(
        "1. Apariencia e Inicio",
        "Abre Configuración desde el menú lateral. En el grupo Personalización, Apariencia permite elegir colores, fuente y Animaciones suaves; en Personalizar Inicio ordena u oculta secciones y ajusta recordatorios. Cada botón abre su pantalla y los cambios se guardan allí.",
      ),
      HelpSection(
        "2. Tasa general",
        "En Finanzas están Tasa de cambio y Denominaciones de efectivo. Abre Tasa de cambio y guarda allí. La tasa se expresa en córdobas por dólar: 36.50 significa C\$36.50 por \$1. No reemplaza las tasas propias que ya guardaste en movimientos.",
      ),
      HelpSection(
        "3. Avisos",
        "Los recordatorios dentro de la app definen tipos y anticipación. El botón Notificaciones añade permiso del navegador, horario y privacidad para recibir avisos.",
      ),
      HelpSection(
        "4. Perfil, respaldo y ayuda",
        "Perfil reúne nombre, correo y contraseña. Respaldar y restaurar permite exportar o recuperar datos. Manual y ayuda contiene las instrucciones de cada función. Comprueba tu sesión antes de compartir información.",
      ),
    ],
  ),
  "personal_home": HelpArticle(
    "Orden de Inicio y recordatorios",
    "Personaliza qué ves y qué compromisos quieres revisar.",
    [
      HelpSection(
        "Mover u ocultar los resúmenes nuevos",
        "Hasta tu próximo ingreso, Qué cambió desde el mes pasado y Pendientes por revisar se añaden después de las secciones existentes. Puedes desmarcarlos, arrastrarlos o seleccionar su posición y guardar. Se conserva tu orden y lo que ya tenías oculto.",
      ),
      HelpSection(
        "1. Elige las secciones",
        "Desmarca lo que quieras ocultar. Así van tus finanzas se controla por separado de las gráficas de gasto. Comparación mensual, patrimonio y calendario se añaden al final por defecto; también puedes ocultarlos o cambiar su posición.",
      ),
      HelpSection(
        "2. Elige el orden",
        "Arrastra desde el asa o elige Posición en el desplegable de cada sección. Guarda para aplicar la nueva distribución en Inicio.",
      ),
      HelpSection(
        "3. Define recordatorios",
        "Activa los tipos que te interesan, los días de anticipación y si quieres incluir vencidos. Estos filtros también se usan para el resumen de notificaciones web.",
      ),
      HelpSection(
        "Si no recibes un aviso",
        "Comprueba también Notificaciones web: navegador activado, permiso permitido y envío habilitado con horario guardado.",
      ),
    ],
  ),
  "notifications": HelpArticle(
    "Notificaciones web",
    "Recibe un resumen diario con vencidos, compromisos de hoy y próximos días.",
    [
      HelpSection(
        "1. Activa el navegador",
        "En una web HTTPS compatible pulsa Activar este navegador y acepta el permiso. El permiso se solicita desde ese botón.",
      ),
      HelpSection(
        "2. Guarda el envío",
        "Activa los recordatorios a tus navegadores y elige hora, zona horaria y privacidad. Para Nicaragua usa America/Managua. Guarda los cambios.",
      ),
      HelpSection(
        "3. Haz una prueba",
        "La prueba no utiliza tus montos y no necesita vencimientos. El diagnóstico distingue aceptación del proveedor, fallos y reintentos. Hay tres intentos por hora; si se agotan, la pantalla indica cuándo puedes volver a probar.",
      ),
      HelpSection(
        "Cómo funciona el resumen",
        "El servidor revisa cada 15 minutos cuando el envío programado está configurado. Envía durante tu hora elegida si hay pendientes que cumplan los tipos y anticipación de Inicio y recordatorios.",
      ),
      HelpSection(
        "Si no llega",
        "Revisa permisos del sitio y del sistema, conexión, horario y filtros. El navegador o el ahorro de energía pueden limitar la entrega. Si la prueba falla, conserva el error y revisa el servicio antes de repetirla.",
      ),
    ],
  ),
  "reminders": HelpArticle(
    "Recordatorios pendientes",
    "Revisa tus compromisos agrupados en vencidos, hoy y próximos días, con filtros por tipo.",
    [
      HelpSection(
        "1. Revisa lo que falta",
        "Se muestran los tipos, anticipación y vencidos que elegiste en Inicio y recordatorios. Una lista vacía puede indicar que no hay pendientes o que tus filtros los excluyen.",
      ),
      HelpSection(
        "2. Abre el compromiso",
        "Toca una fila para entrar al módulo correspondiente y revisar el registro actual. Consultar el recordatorio no registra un pago.",
      ),
      HelpSection(
        "3. Actualiza después de pagar",
        "Registra el pago en su módulo y actualiza los pendientes. Los avisos recibidos antes del pago pueden seguir visibles en el sistema aunque la lista actual ya haya cambiado.",
      ),
    ],
  ),
  "quick_templates": HelpArticle(
    "Registro rápido",
    "Reutiliza cuenta, categoría y descripción de movimientos frecuentes.",
    [
      HelpSection(
        "1. Guarda una plantilla",
        "Prepara una operación frecuente con los datos que quieras reutilizar. Crear la plantilla no registra un movimiento ni cambia saldos.",
      ),
      HelpSection(
        "2. Úsala cuando corresponda",
        "Abre una plantilla para preparar el movimiento. Revisa fecha, monto, cuenta y categoría antes de guardar el registro real.",
      ),
      HelpSection(
        "3. Mantén la lista",
        "Cambia los datos de la plantilla si deja de ser correcta o elimínala si ya no la usas. No modifica operaciones históricas.",
      ),
    ],
  ),
  "reconciliation": HelpArticle(
    "Conciliar saldos",
    "Compara tu saldo registrado con el banco o el efectivo a la misma fecha.",
    [
      HelpSection(
        "1. Elige una referencia",
        "Selecciona cuenta y fecha de revisión. Usa el saldo del banco o el efectivo contado para esa misma referencia.",
      ),
      HelpSection(
        "2. Lee la diferencia",
        "Compara el saldo calculado por la app con el saldo real que ingreses. Revisa movimientos faltantes, duplicados, fechas, apertura y pagos vinculados.",
      ),
      HelpSection(
        "3. Guarda la revisión",
        "Añade una nota que explique lo revisado. Guardar una conciliación de saldo deja constancia de la diferencia y no crea automáticamente un ingreso o gasto de ajuste.",
      ),
      HelpSection(
        "No confundas las dos conciliaciones",
        "Conciliar un saldo compara una cuenta completa. Marcar un movimiento como conciliado indica que verificaste ese registro y puede proteger su edición.",
      ),
    ],
  ),
  "notes": HelpArticle(
    "Notas",
    "Organiza tus apuntes y edita el contenido de la nota seleccionada.",
    [
      HelpSection(
        "1. Selecciona o crea",
        "En pantalla amplia el listado queda a la izquierda y la hoja a la derecha. En móvil abre una nota desde el listado para editarla.",
      ),
      HelpSection(
        "2. Da formato",
        "Selecciona el texto antes de aplicar negrita, color o tamaño desde la barra disponible. Revisa el resultado en la nota actual.",
      ),
      HelpSection(
        "3. Guarda los cambios",
        "Comprueba el título y guarda antes de salir. Si aparece un aviso de cambios sin guardar, elige si quieres conservarlos o descartarlos.",
      ),
      HelpSection(
        "Eliminar",
        "Verifica qué nota tienes seleccionada antes de confirmar. Escribe información personal solo cuando necesites conservarla en tu cuenta.",
      ),
    ],
  ),
  "statistics": HelpArticle(
    "Estadísticas",
    "Explora evolución, resúmenes y siete explicaciones en Entiende tus números. En Evolución, el marcador conserva los filtros como reporte favorito.",
    [
      HelpSection(
        "Uso del ingreso y gastos crecientes",
        "En Entiende tus números elige ¿En qué se fue mi ingreso? o Gastos que están creciendo. El primero explica entradas y salidas de cuentas en moneda original, incluye pagos de tarjeta sin sumar otra vez sus compras y distingue capital de préstamos y ahorro reservado actual. No afirma qué ingreso financió cada compra. El segundo compara tres meses completos anteriores al elegido; una categoría debe aumentar en ambos pasos. Usa tasas de movimientos o general; categorías con conversiones incompletas no se señalan. Toca un mes bajo la categoría para ver solo sus movimientos originales, de 25 en 25.",
      ),
      HelpSection(
        "1. Elige el análisis",
        "En Entiende tus números, abre el selector Resumen: cambio de saldo, disponible de tarjeta, comparación mensual, patrimonio, costos de deudas, calendario o cierre mensual. Solo se carga la fuente que abres. Cada resumen tiene sus propios filtros.",
      ),
      HelpSection(
        "2. Comparación y calendario",
        "Compara los mismos días del mes anterior. Las devoluciones reducen el gasto una sola vez; capital y transferencias no se duplican como gasto. El calendario muestra ingresos y gastos financieros, no el saldo. Toca una fecha para ver los movimientos originales. Cargar 25 más continúa el detalle. Si faltan tasas, el total se avisa como incompleto.",
      ),
      HelpSection(
        "3. Cuentas y tarjetas",
        "El cambio del saldo explica todo el mes en la moneda de la cuenta: inicio + entradas − salidas = final. Incluye transferencias, capital y registros futuros de ese mes. Disponible de tarjeta muestra la situación actual con flotantes, reservas bonificables y tasa del límite; no uses la tasa de una compra para forzar coincidencia con el banco.",
      ),
      HelpSection(
        "4. Patrimonio y costos",
        "Patrimonio mantiene USD y NIO separados y muestra la última captura de cada mes, hasta seis meses. No inventa meses anteriores. Guarda una situación desde Patrimonio histórico. Los costos separan capital, intereses, seguro y comisiones; el seguro se extrae de los cargos para no duplicarlo. Toca un préstamo para abrir su historial completo.",
      ),
      HelpSection(
        "5. Cierre y cálculo",
        "El resumen del cierre se actualiza con los datos actuales; no significa que el mes esté cerrado. Revisar y cerrar mes permite conciliar y guardar una fotografía. Ver cómo se calcula explica alcance, tasas y exclusiones. Los detalles conservan moneda original y muestran equivalencia cuando corresponde.",
      ),
      HelpSection(
        "6. En Inicio",
        "Comparación mensual, evolución del patrimonio y calendario se añaden al final por defecto. En Configuración > Personalizar Inicio puedes moverlos, elegir posición u ocultarlos. Tu orden y las secciones ya ocultas se conservan.",
      ),
    ],
  ),
  "movement_form": HelpArticle(
    "Registrar o editar un movimiento",
    "Revisa estos campos antes de guardar una operación real.",
    [
      HelpSection(
        "1. Tipo y cuenta",
        "Elige ingreso, gasto o transferencia. La cuenta determina la moneda principal. Una transferencia necesita otra cuenta tuya como destino.",
      ),
      HelpSection(
        "2. Importe y conversión",
        "Escribe un monto positivo sin separadores de miles, con hasta seis decimales. Entre monedas, introduce córdobas por \$1 y comprueba lo recibido.",
      ),
      HelpSection(
        "3. Fecha y revisión",
        "Usa la fecha real y revisa categoría, descripción y referencia. Los importes mostrados se presentan con dos decimales con redondeo habitual (5 o más en el tercer decimal aumenta el segundo); el dato puede conservar seis.",
      ),
      HelpSection(
        "Guardar",
        "La guía solo explica. Al cerrarla puedes revisar y pulsar Guardar; en modo práctica se crea únicamente una simulación.",
      ),
    ],
  ),
  "account_form": HelpArticle(
    "Crear o editar una cuenta",
    "Define moneda y saldo inicial sin repetir movimientos existentes.",
    [
      HelpSection(
        "1. Nombre y moneda",
        "Identifica banco o efectivo y la moneda real. Cambiar la moneda no es una operación de cambio de divisas.",
      ),
      HelpSection(
        "2. Saldo de apertura",
        "Introduce el saldo anterior al inicio del historial. No sumes de nuevo entradas que ya registraste.",
      ),
      HelpSection(
        "3. Datos bancarios",
        "Comprueba número, titular e IBAN si los usarás para compartir instrucciones. Revisa y guarda al terminar.",
      ),
    ],
  ),
  "card_form": HelpArticle(
    "Crear o editar una tarjeta",
    "Distingue límite, deuda previa y fechas del banco.",
    [
      HelpSection(
        "Condiciones y membresía anual",
        "Puedes guardar una membresía anual de referencia en la moneda del límite. No genera un gasto automáticamente: registra el cargo real cuando aparezca. Desde la instalación de Revisar y organizar, guardar cambios de límite, tasas, días y membresía conserva una instantánea con antes y después. No reconstruye fechas antiguas ni cambia las tasas guardadas en movimientos.",
      ),
      HelpSection(
        "1. Banco y referencia",
        "Identifica el banco y la tarjeta. Los últimos dígitos permiten distinguir varias del mismo banco.",
      ),
      HelpSection(
        "2. Límite y tasa",
        "Elige la moneda del límite compartido y la tasa que estima su disponible. Esa tasa no convierte las deudas históricas.",
      ),
      HelpSection(
        "3. Apertura y vencimientos",
        "Indica la deuda anterior al historial en cada moneda y revisa días de corte y pago. Evita repetir compras ya ingresadas.",
      ),
    ],
  ),
  "person_form": HelpArticle(
    "Movimiento con una persona",
    "Elige quién compró o pagó y comprueba cómo cambia el saldo.",
    [
      HelpSection(
        "1. Concepto y dirección",
        "Selecciona compra, pago o saldo anterior y lee los nombres del selector. Positivo aumenta lo que tú debes; negativo aumenta lo que te deben.",
      ),
      HelpSection(
        "2. Moneda y tasa",
        "Escribe el importe positivo. Si es USD, revisa su tasa histórica en córdobas por dólar y el equivalente aplicado.",
      ),
      HelpSection(
        "3. Revisa el saldo",
        "Comprueba fecha y efecto antes de guardar. Después de un pago verifica la etiqueta del saldo restante; un importe mostrado redondeado puede dejar una pequeña diferencia.",
      ),
    ],
  ),
  "zero_form": HelpArticle(
    "Registrar un plan tasa cero",
    "El modo de registro decide si se incorpora deuda o solo se organiza una ya existente.",
    [
      HelpSection(
        "1. Origen del plan",
        "Compra nueva agrega una compra. Ya incluido evita duplicar deuda existente. No incluido incorpora el pendiente según el formulario.",
      ),
      HelpSection(
        "2. Monto y cuotas",
        "Usa monto original completo, moneda, número total de cuotas y cuotas completas pagadas antes de registrarlo.",
      ),
      HelpSection(
        "3. Confirmación",
        "Revisa fechas y efecto explicado en el formulario. La guía no crea compras ni aplica pagos por ti.",
      ),
    ],
  ),
  "finance_tools": HelpArticle(
    "Organización del menú",
    "Encuentra cada función por lo que quieres hacer, agrupada por tarea.",
    [
      HelpSection(
        "1. Tu sesión",
        "El menú comienza con tu usuario y correo. Se retiraron el título grande de la app y la fila superior de Inicio para aprovechar el espacio. Cierra el menú para volver a la pantalla principal.",
      ),
      HelpSection(
        "2. Seis grupos",
        "Mi dinero contiene cuentas, tarjetas y préstamos. Movimientos reúne el historial, registro rápido y revisión de duplicados. Planificación reúne disponible, metas, presupuestos, sobres y suscripciones. Análisis contiene estadísticas, patrimonio, gastos por categoría, reportes y revisión de cifras/cierre mensual. Notas tiene un acceso directo. Categorías, reglas, importación, pendientes de sincronizar e historial de cambios están en Configuración → Organización y mantenimiento. Configuración es un único acceso que abre una pantalla con los botones de apariencia, Inicio, menú, notificaciones, respaldo, perfil, tasa y ayuda.",
      ),
      HelpSection(
        "3. Un grupo a la vez",
        "Al desplegar una sección se cierra la anterior. Las opciones abren directamente su pantalla; ya no hace falta pasar por un catálogo de herramientas.",
      ),
      HelpSection(
        "4. Pendientes y compra dividida",
        "El número de Pendientes de sincronizar corresponde solo a este usuario y dispositivo, y se actualiza al abrir el menú o cambiar la cola. Para dividir una compra, abre Movimientos → Nuevo movimiento y activa Dividir en categorías junto al monto.",
      ),
    ],
  ),
  "tools_import": HelpArticle(
    "Importar movimientos bancarios",
    "Carga CSV o Excel sin volver a escribir cada movimiento.",
    [
      HelpSection(
        "1. Prepara el archivo",
        "Usa CSV UTF-8 o XLSX, con encabezados en la primera fila. Hasta 1,000 movimientos y 5 MB. En Excel elige una hoja y convierte fórmulas a valores. Importa una sola cuenta y moneda por archivo.",
      ),
      HelpSection(
        "2. Asigna las columnas",
        "Selecciona cuenta, fecha, importe, descripción y referencia. Opcionalmente valida la columna de moneda. Elige explícitamente día/mes/año, mes/día/año o ISO y el separador decimal real. Cambiar el separador CSV exige abrir el archivo de nuevo.",
      ),
      HelpSection(
        "3. Revisa los signos",
        "Puedes usar importes con signo, todos ingresos, todos gastos, o columnas separadas de cargos y abonos positivos. No incluyas pagos de tarjeta, préstamos ni transferencias: usa sus módulos para vincularlos correctamente.",
      ),
      HelpSection(
        "4. Prepara y confirma",
        "La vista previa excluye coincidencias por cuenta, moneda, tipo, fecha, importe y descripción o referencia. También excluye filas idénticas del mismo archivo. Una coincidencia es una advertencia, no prueba de duplicado; si son dos operaciones legítimas, revisa y registra la adicional manualmente.",
      ),
      HelpSection(
        "5. Si se corta el envío",
        "Cada fila se conserva en Pendientes antes de enviarla. Abre Pendientes de sincronizar y reintenta; se reconoce la misma operación. Revisa esa cola antes de volver a importar el archivo. Los registros confirmados sí afectan tus saldos.",
      ),
    ],
  ),
  "tools_rule": HelpArticle(
    "Reglas de categoría",
    "Sugiere categorías según la descripción, sin cambiar el importe.",
    [
      HelpSection(
        "1. Crea la regla",
        "Pulsa Añadir, escribe un nombre y al menos dos letras que deba contener la descripción. Elige ingreso o gasto y una categoría activa del mismo tipo.",
      ),
      HelpSection(
        "2. Decide la prioridad",
        "Se usa la primera coincidencia: la regla creada o editada más recientemente. Las mayúsculas no cambian el resultado. Una categoría elegida manualmente tiene prioridad.",
      ),
      HelpSection(
        "3. Dónde se aplica",
        "La importación y el registro pendiente preparan la categoría antes de confirmar. En el formulario normal pulsa Aplicar categoría sugerida por regla. No se reclasifica el historial automáticamente.",
      ),
      HelpSection(
        "4. Edita con cuidado",
        "Abre una regla para editar o usa su menú para eliminarla. Si cambió en otro dispositivo, actualiza. Si una categoría se desactiva, revisa la regla antes de usarla.",
      ),
    ],
  ),
  "tools_split": HelpArticle(
    "Compra dividida entre categorías",
    "Registra un solo movimiento de cuenta y reparte su importe sin duplicarlo.",
    [
      HelpSection(
        "1. Abre Nuevo movimiento",
        "Ve a Movimientos → Ver movimientos → Nuevo movimiento. Selecciona ingreso o gasto, cuenta y monto; activa Dividir en categorías junto al importe. La opción corresponde a registros nuevos de cuentas y efectivo.",
      ),
      HelpSection(
        "2. Distribuye el total",
        "Introduce entre 2 y 30 partes positivas, cada una con una categoría del tipo correcto. El formulario muestra lo que falta por distribuir. Las partes deben sumar exactamente el total, con hasta seis decimales.",
      ),
      HelpSection(
        "3. Guarda una sola operación",
        "Guardar envía un único movimiento bancario. Inicio, presupuestos y reportes utilizan sus partes por categoría. El historial conserva un solo débito o ingreso.",
      ),
      HelpSection(
        "4. Si se interrumpe",
        "Antes del envío se conserva una identificación local de la operación. Si no se confirma la respuesta, abre Movimientos → Pendientes de sincronizar y reintenta antes de registrar otra vez. Si habías elegido un comprobante, adjúntalo después de confirmar la sincronización.",
      ),
      HelpSection(
        "5. Cambiar una distribución",
        "Puedes editar fecha, descripción y referencia del registro confirmado. Para cambiar importe, cuenta, tipo o distribución, elimina el movimiento y créalo nuevamente con sus partes. Eliminarlo retira el movimiento completo.",
      ),
    ],
  ),
  "tools_backup": HelpArticle(
    "Respaldar y restaurar tus datos",
    "Recupera registros y comprobantes propios desde un ZIP privado.",
    [
      HelpSection(
        "1. Antes de respaldar",
        "Sincroniza los pendientes locales. El respaldo financiero se obtiene en una misma consulta; los comprobantes se descargan después. Evita cambiarlos mientras termina. Límite: 20 MB de datos y 100 MB de adjuntos; si se supera, no se genera una copia parcial.",
      ),
      HelpSection(
        "2. Descarga el ZIP",
        "Pulsa Descargar respaldo completo. Incluye registros financieros, notas, planificación, herramientas, configuraciones personales y comprobantes propios. Guárdalo en privado: contiene datos personales legibles.",
      ),
      HelpSection(
        "3. Qué queda fuera",
        "No incluye contraseñas, sesiones, permisos para compartir, suscripciones push, claves del servidor ni pendientes locales. Tampoco configura un proyecto Supabase nuevo. No reemplaza las copias administrativas del servidor.",
      ),
      HelpSection(
        "4. Revisa antes de restaurar",
        "Solo admite el mismo usuario. Abre el ZIP y revisa las tablas y registros por recuperar. Los idénticos se omiten; cualquier registro existente diferente detiene la operación. Nunca sobrescribe ni elimina registros actuales.",
      ),
      HelpSection(
        "5. Confirma y verifica",
        "Los datos financieros se restauran de forma atómica; después se suben los comprobantes faltantes. Si un adjunto falla, conserva el ZIP y reintenta. Los archivos distintos no se sobrescriben. Actualiza Inicio y compara los saldos al terminar.",
      ),
    ],
  ),
  "tools_networth": HelpArticle(
    "Patrimonio histórico",
    "Mide la posición financiera con capturas reales desde hoy.",
    [
      HelpSection(
        "1. Interpreta el total",
        "Suma cuentas, bienes estimados, capital por cobrar y saldo neto con personas; resta tarjetas y capital de préstamos. Un saldo a favor en tarjeta reduce esa deuda. Mantiene dólares y córdobas separados; no usa límites de tarjeta como activos.",
      ),
      HelpSection(
        "2. Añade bienes",
        "En Análisis → Patrimonio → Mis bienes y activos registra un valor estimado de carro, propiedad u otra inversión. No repitas dinero de cuentas, tarjetas ni préstamos por cobrar: ya se incluyen. Actualiza las estimaciones cuando cambien.",
      ),
      HelpSection(
        "3. Guarda la captura",
        "Pulsa Guardar situación de hoy. Puede actualizar la captura de ese mismo día y moneda, sin crear otra. No se inventa patrimonio pasado ni se reconstruye con saldos de hoy.",
      ),
      HelpSection(
        "4. Revisa la gráfica",
        "Elige moneda y toca un punto para ver fecha e importe. Consulta hasta 365 capturas recientes por moneda en esta vista. Las capturas anteriores conservan los importes guardados aunque luego cambie una estimación.",
      ),
    ],
  ),
  "tools_asset": HelpArticle(
    "Bienes y activos estimados",
    "Añade valores que todavía no están en tus cuentas.",
    [
      HelpSection(
        "1. Registra una estimación",
        "Escribe nombre, moneda y valor actual. Esto no crea un ingreso ni una compra.",
      ),
      HelpSection(
        "2. Evita contar dos veces",
        "No registres como bien una cuenta bancaria, préstamo por cobrar o saldo de tarjeta: el patrimonio ya los incorpora.",
      ),
      HelpSection(
        "3. Mantén el valor actual",
        "Actualiza la estimación cuando corresponda. Las capturas previas del patrimonio mantienen su historia.",
      ),
    ],
  ),
  "tools_envelope": HelpArticle(
    "Presupuesto por sobres",
    "Conserva asignaciones y sobrantes entre meses sin crear dinero.",
    [
      HelpSection(
        "1. Crea un sobre",
        "Elige una categoría de gasto, moneda y fecha de inicio. Solo puede existir un sobre por categoría y moneda para no asignar el mismo gasto dos veces.",
      ),
      HelpSection(
        "2. Asigna dinero real",
        "Total asignado acumulado es todo lo que has separado desde la fecha de inicio. Si asignaste 100 y agregas 50 después, edita a 150. No es una nueva asignación mensual automática. Se verifica que los disponibles de sobres no superen cuentas menos reservas de metas.",
      ),
      HelpSection(
        "3. Se descuenta el gasto confirmado",
        "Disponible = asignado acumulado menos gasto neto desde la fecha de inicio. Incluye compras de cuentas y tarjetas de la misma moneda, devoluciones y partes de compras divididas. Las comisiones de retiro cuentan como gasto; el capital y pagos de tarjeta no se vuelven a descontar.",
      ),
      HelpSection(
        "4. El sobrante se conserva",
        "No se reinicia al cambiar de mes. Un disponible negativo indica sobregasto. Sin asignar compara tus cuentas con metas y sobres: si es negativo, revisa el reparto; no descuenta compromisos futuros. La asignación no mueve dinero ni se suma otra vez a las reservas de planificación; elige conscientemente cómo repartir tus compromisos.",
      ),
      HelpSection(
        "5. Cuentas con moneda diferente",
        "Cada sobre usa su moneda original. Si pagas en otra moneda, crea el sobre correspondiente a esa moneda; esta versión no mezcla tasas en la asignación.",
      ),
    ],
  ),
  "tools_favorite": HelpArticle(
    "Reportes favoritos",
    "Reabre gráficas con sus filtros guardados.",
    [
      HelpSection(
        "1. Guarda desde una gráfica",
        "En las gráficas de evolución de Estadísticas o Mis cuentas pulsa el marcador. Se guardan origen, tipo, entidad, moneda, fechas, agrupación y acumulado.",
      ),
      HelpSection(
        "2. Abre el reporte",
        "Ve a Análisis → Favoritos y toca su nombre. Consulta datos actuales con los filtros guardados; toca la línea para ver los movimientos. No es una captura estática.",
      ),
      HelpSection(
        "3. Fechas y entidades",
        "Las fechas guardadas son fijas. Si creas uno desde Nuevo reporte, se abre el mes actual con todas las entidades. Si una cuenta ya no existe, la vista vuelve a todas: revisa el selector antes de comparar.",
      ),
      HelpSection(
        "4. Administra tus favoritos",
        "Usa el menú de cada elemento para editar su configuración general o eliminarlo. Para guardar una selección nueva de fechas o entidad, configúrala en la gráfica y guarda otro favorito.",
      ),
    ],
  ),
  "tools_offline": HelpArticle(
    "Registro sin conexión y sincronización",
    "Conserva registros locales antes de confirmarlos en el servidor.",
    [
      HelpSection(
        "1. Prepara el dispositivo",
        "Abre Pendientes de sincronizar con conexión al menos una vez. Se guardan cuentas y categorías de tu usuario para completar el formulario cuando la conexión falle. Mantén abierta la app: no se promete un arranque completo sin internet después de cerrarla.",
      ),
      HelpSection(
        "2. Registra un pendiente",
        "Admite ingresos y gastos, incluso con categorías divididas, sin adjuntos. Para transferencias, pagos de préstamo o tarjeta y comprobantes usa sus módulos con conexión. El pendiente no cambia saldos ni reportes hasta confirmarlo.",
      ),
      HelpSection(
        "3. Sincroniza al recuperar conexión",
        "Pulsa Sincronizar. Se envían en orden de creación y el servidor valida de nuevo las cuentas y categorías. Un reintento conserva su identificación: una respuesta perdida no duplica el registro. Ante un error se detiene y conserva el pendiente y los siguientes.",
      ),
      HelpSection(
        "4. Si debes descartar",
        "Descartar borra solo la copia local, no anula un movimiento que ya llegó al servidor. Si perdiste conexión durante el envío, primero reintenta la sincronización. Si se eliminó un movimiento confirmado, un reintento antiguo no lo vuelve a crear.",
      ),
      HelpSection(
        "5. Protege los pendientes",
        "Se aíslan por usuario y dispositivo, con hasta 1,000 registros. No borres los datos del navegador, desinstales ni cambies de dispositivo antes de enviarlos. Los respaldos del servidor no contienen esta cola local.",
      ),
    ],
  ),
  "planning_cash": HelpArticle(
    "Disponible y proyección",
    "Consulta cuánto puedes usar y cómo podrían evolucionar tus cuentas.",
    [
      HelpSection(
        "Servicios separados",
        "Disponible, Proyección y carga del próximo mes no suman automáticamente Gastos fijos y suscripciones. Se gestionan desde su pantalla, que conserva todos sus registros. Las previsiones manuales permanecen: si duplican un corte o cuota, corrige esa previsión. El mismo alcance se aplica a los resúmenes de Inicio que usan esta proyección. En celular, Nueva previsión queda en la barra inferior y no tapa los importes.",
      ),
      HelpSection(
        "Carga del próximo mes",
        "En Disponible despliega Próximo mes: pagos e ingresos previstos. Cubre todo el siguiente mes calendario, separa cuotas y cortes registrados de previsiones manuales estimadas, sin sumar servicios ni suscripciones automáticos, avisa importes desconocidos y compara con ingresos previstos. La diferencia no equivale al saldo: no suma el dinero actual. Las previsiones manuales no crean movimientos y pueden duplicar compromisos si anotas dos veces el mismo pago. Se mantiene la selección de cuentas; las obligaciones sin cuenta asignada siguen incluidas.",
      ),
      HelpSection(
        "1. Elige alcance",
        "Abre Planificación → Disponible y proyección. Elige moneda y las cuentas que quieres incluir; las cifras corresponden a esa selección.",
      ),
      HelpSection(
        "2. Disponible",
        "Reserva metas y compromisos hasta el próximo ingreso previsto. Si no hay uno, usa los próximos 30 días. Ese ingreso no se suma al saldo real hasta registrarlo.",
      ),
      HelpSection(
        "3. Proyección",
        "La pestaña Proyección muestra los próximos 30 días con ingresos y salidas previstos. Los pagos vencidos se sitúan hoy; los importes desconocidos se avisan en vez de inventarse. Toca la línea para consultar una fecha.",
      ),
      HelpSection(
        "4. Añade previsiones",
        "Nueva previsión registra una expectativa, no un movimiento real. Revisa el resultado al confirmar ingresos o pagos reales. Las metas tienen su acceso separado en Planificación → Metas de ahorro.",
      ),
    ],
  ),

  "planning_goals": HelpArticle(
    "Metas de ahorro",
    "Acceso directo a tus objetivos, aportes y dinero apartado.",
    [
      HelpSection(
        "1. Crea una meta",
        "Abre Planificación → Metas de ahorro → Nueva meta. Define nombre, moneda, importe objetivo y fecha. Si hay dinero apartado, elige una cuenta propia de la misma moneda.",
      ),
      HelpSection(
        "2. Revisa el aporte",
        "La app calcula cuánto separar por mes según lo que falta y el plazo. Si ya pasó la fecha, muestra el pendiente actual. El aporte sugerido no realiza una transferencia.",
      ),
      HelpSection(
        "3. Aparta sin duplicar",
        "El importe ya apartado se reserva al calcular disponible y proyección; no cambia el saldo bancario ni crea un ingreso. No asignes el mismo dinero a más de una meta.",
      ),
      HelpSection(
        "4. Edita y archiva",
        "Actualiza la meta cuando cambien tus planes. Al archivarla deja de reservarse ese importe. La vista incluye metas activas y las últimas 50 archivadas.",
      ),
    ],
  ),

  "settings_profile": HelpArticle(
    "Perfil",
    "Administra los datos de tu cuenta de acceso.",
    [
      HelpSection(
        "1. Abre tu perfil",
        "Ve a Configuración → Perfil. Desde aquí eliges cambiar nombre, correo electrónico o contraseña.",
      ),
      HelpSection(
        "2. Revisa antes de confirmar",
        "Cada acción abre su propio formulario. Un cambio de correo puede requerir confirmación por correo según tu configuración de Supabase.",
      ),
      HelpSection(
        "3. Comprueba la sesión",
        "Al volver al menú, revisa tu nombre y correo activo. Cambiar estos datos no mueve dinero ni modifica tus cuentas financieras.",
      ),
    ],
  ),

  "settings_rate": HelpArticle(
    "Tasa de cambio",
    "Configura la tasa general en córdobas por dólar.",
    [
      HelpSection(
        "1. Escribe la tasa",
        "Abre Configuración → Tasa de cambio. Introduce cuántos córdobas equivalen a un dólar, con hasta seis decimales.",
      ),
      HelpSection(
        "2. Guarda y revisa",
        "Pulsa Guardar tasa. Al volver, Inicio actualiza sus cálculos. Se utiliza como tasa general donde no corresponda una tasa propia del movimiento o de la tarjeta.",
      ),
      HelpSection(
        "3. Importes originales",
        "La tasa de consulta no cambia monedas ni importes guardados, ni registra ganancias, pérdidas o transferencias.",
      ),
    ],
  ),
  "money_review": HelpArticle(
    "Revisar cifras y cierre mensual",
    "Distingue gasto financiero de dinero que entra o sale y conserva cada cierre.",
    [
      HelpSection(
        "1. Selecciona el mes",
        "Abre Análisis → Revisar cifras y cierre mensual. Elige cualquier día del mes y la moneda de presentación. Los saldos de cuenta conservan su moneda original. La revisión permite un mes cada vez.",
      ),
      HelpSection(
        "2. Comprende cada cifra",
        "Resultado financiero cuenta compras y gastos, resta devoluciones de tarjeta y suma solo intereses y cargos de préstamos. Pagar la tarjeta o devolver capital no vuelve a generar gasto. Recuperar capital prestado es entrada, no ingreso ganado. Los intereses cobrados sí son ingreso.",
      ),
      HelpSection(
        "3. Explica el saldo",
        "Despliega una cuenta: saldo al inicio + entradas − salidas = saldo al final. Las transferencias y pagos afectan el dinero de la cuenta. Resumen actual muestra todo el historial; no confundirlo con el saldo del mes seleccionado. Conciliar saldo abre el último día de ese mes.",
      ),
      HelpSection(
        "4. Compara las fuentes",
        "Comparar Inicio, categorías y reporte utiliza el mismo mes y contrasta valores exactos. Si alguien cambia datos mientras consultas, actualiza y repite. Una conversión sin tasa se indica como parcial y no se certifica como coincidente. La comparación no modifica registros.",
      ),
      HelpSection(
        "5. Prepara el cierre",
        "Revisa posibles duplicados y sincroniza operaciones locales. Concilia las cuentas al último día del mes. Una conciliación coincide cuando su saldo guardado y el saldo reconstruido coinciden a centavos. Una corrección retroactiva puede invalidarla. Los pendientes de otros dispositivos deben sincronizarse allí.",
      ),
      HelpSection(
        "6. Guarda y consulta",
        "Solo se guarda un mes terminado. Revisa advertencias, escribe una nota y confirma. Cada versión es una fotografía inmutable; una versión nueva conserva las anteriores. Si los datos cambiaron desde la vista previa, actualiza antes de cerrar. Se muestran las últimas 25 versiones del mes.",
      ),
      HelpSection(
        "7. Exporta y conserva",
        "Abre una versión para verla y exportarla a PDF. La exportación usa su fotografía, no valores actuales. Los totales USD y NIO son equivalentes de los mismos movimientos y no se suman entre sí. Los cierres y el registro de auditoría no forman parte del respaldo JSON anterior; conserva los PDF de tus cierres. No se bloquean ediciones posteriores.",
      ),
    ],
  ),
  "financial_audit": HelpArticle(
    "Historial de cambios",
    "Consulta valores anteriores y posteriores sin descargar todo el historial.",
    [
      HelpSection(
        "1. Abre el historial",
        "Ve a Análisis → Historial de cambios. También puedes abrir el historial de un movimiento desde su diálogo de detalle. Elige un módulo o consulta el registro específico.",
      ),
      HelpSection(
        "2. Revisa lo que cambió",
        "Despliega un registro para ver valores anteriores y posteriores: importe, moneda, tasa, cuenta, categoría, fecha, descripción y estado. Creado, Modificado y Eliminado indican la operación confirmada; una modificación sin cambios de estos campos no añade ruido.",
      ),
      HelpSection(
        "3. Comprueba el autor",
        "Se distingue tu usuario, otro usuario autorizado o un proceso del sistema. El historial muestra registros de los que eres titular. Las cuentas compartidas conservan además su historial propio para sus participantes.",
      ),
      HelpSection(
        "4. Alcance y precisión",
        "Comienza desde la instalación de esta actualización. No inventa ni reconstruye cambios anteriores. Los valores de auditoría se muestran como datos exactos originales, con hasta seis decimales, para distinguir cambios menores al centavo. No hay botón para borrar o alterar este historial.",
      ),
      HelpSection(
        "5. Carga más si lo necesitas",
        "La consulta carga 25 entradas por página con cursor, filtradas en el servidor. Cargar siguientes 25 trae solo la página siguiente. No restaura automáticamente valores anteriores: corrige el registro desde su módulo de origen.",
      ),
    ],
  ),
  "menu_preferences": HelpArticle(
    "Personalizar menú",
    "Deja visibles las funciones que utilizas sin eliminar sus datos.",
    [
      HelpSection(
        "1. Elige las opciones",
        "Abre Configuración → Personalizar menú. Marca las opciones que quieres ver en cada grupo. Desmarcar una opción la oculta únicamente del menú lateral.",
      ),
      HelpSection(
        "2. Guarda",
        "Pulsa Guardar menú. La preferencia pertenece a tu usuario y se aplica al abrir el menú. Si un grupo queda sin opciones visibles, también se oculta su encabezado.",
      ),
      HelpSection(
        "3. Recupera accesos",
        "Configuración siempre permanece visible. Usa Mostrar todas las opciones y guarda para restaurar el menú completo. Ocultar no elimina cuentas, no cambia cálculos, no desactiva recordatorios ni cambia permisos; pueden seguir existiendo accesos desde otras pantallas.",
      ),
    ],
  ),
  "cash_count": HelpArticle(
    "Desglose de efectivo",
    "Cuenta tus billetes y monedas y compara el total con lo registrado.",
    [
      HelpSection(
        "1. Abre tu efectivo",
        "Ve a Mi dinero → Cuentas y efectivo, selecciona una cuenta de tipo Efectivo y busca Desglose de efectivo. Pulsa Contar efectivo o Actualizar conteo. También aparece desde Conciliar saldo de esa cuenta. Cada conteo pertenece a una cuenta y moneda, sin conversión.",
      ),
      HelpSection(
        "2. Elige la fecha",
        "Usa la fecha en que hiciste el conteo. El saldo de comparación es el registrado al terminar ese día, por eso puede diferir del saldo actual si tienes movimientos con otras fechas. Actualizar saldo conserva las cantidades que estás contando.",
      ),
      HelpSection(
        "3. Cuenta por denominación",
        "Escribe una cantidad entera o usa + y −. Billetes y monedas tienen subtotales separados, incluso si comparten valor: un billete de C\$10 y una moneda de C\$10 son dos denominaciones distintas. Filtra Todo, Billetes o Monedas para trabajar con comodidad. Las opciones se cargan de tu catálogo editable en Configuración → Finanzas → Denominaciones de efectivo; también puedes abrirlo desde el contador. El total permanece visible al pie.",
      ),
      HelpSection(
        "4. Comprueba la diferencia",
        "Total contado = suma de denominación × cantidad. Faltan o Sobran compara ese total con el saldo registrado de la fecha. Coincide a centavos aplica el mismo redondeo habitual de la app; cualquier fracción exacta se conserva. Si hay una cantidad inválida, corrígela antes de guardar.",
      ),
      HelpSection(
        "5. Guarda el conteo",
        "Guardar conteo conserva el desglose y una verificación de saldo en la misma operación. No crea ingresos, gastos ni ajustes. Si el saldo cambió mientras contabas, pulsa Actualizar saldo, revisa la diferencia y guarda otra vez. Si se interrumpe la respuesta, puedes reintentar el mismo conteo sin duplicar su verificación.",
      ),
      HelpSection(
        "6. Si no tienes efectivo",
        "Usa Marcar que no hay efectivo para indicar un conteo físico de cero. Abrir la pantalla no interpreta los campos vacíos como una verificación realizada. Nuevo conteo limpia solo el borrador; nunca elimina conteos guardados.",
      ),
      HelpSection(
        "7. Reutiliza y consulta",
        "El panel Desglose de efectivo de la cuenta muestra el conteo de fecha más reciente (si hay varios del mismo día, el último guardado), sus cantidades en tarjetas por denominación y la diferencia con el saldo actual. Ver las denominaciones permite desplegar el resto si hay más de seis. Conserva las denominaciones originales, aunque luego edites el catálogo. Es una fotografía; no representa automáticamente el dinero que tienes hoy. En Historial consulta los últimos 25 conteos de la cuenta. Usar cantidades como borrador copia las unidades a la fecha seleccionada para que las revises. Reemplazar un borrador en curso requiere confirmación.",
      ),
      HelpSection(
        "8. Qué se actualiza",
        "Los movimientos cambian el saldo, pero no indican qué billetes entregaste o recibiste. Actualiza el conteo físicamente cuando lo necesites. Las cantidades guardadas son fotografías, no un inventario automático por movimiento. Este historial empieza al instalar la función y no forma parte del respaldo JSON anterior. El borrador sin guardar permanece solo mientras está abierta esta pantalla.",
      ),
    ],
  ),
  "cash_denominations": HelpArticle(
    "Denominaciones de efectivo",
    "Personaliza billetes y monedas conservando los conteos anteriores.",
    [
      HelpSection(
        "1. Elige tu moneda",
        "Abre Configuración → Finanzas → Denominaciones de efectivo. Selecciona USD o NIO. El catálogo pertenece a tu usuario y se aplica a tus cuentas de efectivo de esa moneda; no cambia el de otras personas.",
      ),
      HelpSection(
        "2. Agrega o edita",
        "Agregar denominación permite elegir Billete o Moneda y el valor de una unidad, con hasta dos decimales. Toca un valor para editarlo. Un billete y una moneda del mismo valor pueden coexistir; no se permiten dos denominaciones activas idénticas del mismo tipo y moneda.",
      ),
      HelpSection(
        "3. Archiva sin perder historia",
        "Desde el menú de una fila puedes archivar o activar. Archivar oculta el valor en conteos nuevos. Editar tipo o valor conserva el anterior como archivado y crea o reactiva el nuevo. Los conteos ya guardados conservan exactamente sus unidades y totales.",
      ),
      HelpSection(
        "4. Continúa un conteo",
        "Desde el contador también puedes abrir Denominaciones. Al volver se carga el catálogo actualizado. Si ya tenías cantidades de un valor archivado, se conservan en el borrador con su aviso. Al copiar un conteo antiguo se conservan todas sus denominaciones, incluso las archivadas.",
      ),
      HelpSection(
        "5. Restaura y revisa",
        "Restaurar iniciales activa los valores iniciales de la moneda y archiva los personalizados. No elimina conteos. Puedes tener hasta 40 valores activos por moneda. Si otro dispositivo modifica el catálogo mientras editas, actualiza antes de guardar otra vez. Cada edición se guarda desde su formulario; no hay un botón global de guardado.",
      ),
    ],
  ),
};

const helpEntryPaths = <String, String>{
  'appearance': 'Configuración → Personalización → Apariencia → ?.',
  'zero': 'Tarjetas → selecciona una tarjeta → Planes tasa cero → ?.',
  'statements': 'Tarjetas → selecciona una tarjeta → Cortes y pagos → ?.',
  'card_history': 'Tarjetas → selecciona una tarjeta → Historial → ?.',
  'card_holds':
      'Tarjetas → selecciona una tarjeta → Flotantes. La ayuda está en ? de Tarjetas.',
  'debt_payments': 'Deudas y préstamos → selecciona la deuda → Abonos → ?.',
  'debt_installments': 'Deudas y préstamos → selecciona la deuda → Cuotas → ?.',
  'person_detail': 'Cuentas con personas → abre la persona → ?.',
  'movement_form': 'Movimientos → Nuevo movimiento → ?.',
  'account_form': 'Mis cuentas → Nueva cuenta → ?.',
  'card_form': 'Tarjetas → Agregar tarjeta → ?.',
  'person_form':
      'Cuentas con personas → abre la persona → Nuevo movimiento → ?.',
  'zero_form': 'Tarjetas → Planes tasa cero → Agregar plan → ?.',
  "quick_templates": "Movimientos → Registro rápido → ?.",
  'reconciliation': 'Mis cuentas → selecciona la cuenta → Conciliar saldo → ?.',
  'dashboard': 'Inicio → ? junto a las acciones superiores.',
  "finance_tools": "Configuración → Manual y ayuda → Organización del menú.",
  "tools_import": "Movimientos → Importar archivo → ?.",
  "tools_rule":
      "Configuración → Organización y mantenimiento → Reglas de categoría → ?.",
  "tools_split":
      "Movimientos → Ver movimientos → Nuevo movimiento → Dividir en categorías → ?.",
  "tools_backup": "Configuración → Respaldar y restaurar → ?.",
  "tools_networth": "Análisis → Patrimonio → ?.",
  "tools_asset": "Análisis → Patrimonio → Mis bienes y activos → ?.",
  "tools_envelope": "Planificación → Sobres → ?.",
  "tools_favorite": "Análisis → Favoritos → ?.",
  "tools_offline": "Movimientos → Pendientes de sincronizar → ?.",

  "planning_cash": "Planificación → Disponible y proyección → ?.",

  "planning_goals": "Planificación → Metas de ahorro → ?.",

  "settings_profile": "Configuración → Perfil → ?.",

  "settings_rate": "Configuración → Tasa de cambio → ?.",
  "money_review": "Análisis → Revisar cifras y cierre mensual → ?.",
  "financial_audit": "Análisis → Historial de cambios → ?.",
  "menu_preferences": "Configuración → Personalizar menú → ?.",
  "cash_count":
      "Mi dinero → Cuentas y efectivo → selecciona efectivo → Contar billetes y monedas → ?.",
  "cash_denominations":
      "Configuración → Finanzas → Denominaciones de efectivo → ?.",
};
