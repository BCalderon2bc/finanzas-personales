class GuideStep {
  const GuideStep(this.target, this.title, this.text);
  final String target, title, text;
}

const guideCatalog = <String, List<GuideStep>>{
  'quick_actions': [
    GuideStep(
      'title',
      'Tus accesos en Inicio',
      'Elige las pantallas que usas más sin cambiar sus datos ni permisos.',
    ),
    GuideStep(
      'overview',
      'Activa los que necesitas',
      'Marca o desmarca accesos. Los botones Mostrar todos, Ocultar todos y Restaurar iniciales permiten preparar la selección.',
    ),
    GuideStep(
      'order',
      'Ordena cada acceso',
      'Arrastra por el asa o elige una posición. Para mover el bloque entero, abre Personalizar Inicio.',
    ),
    GuideStep(
      'save',
      'Guarda tus preferencias',
      'Guardar accesos confirma la selección y el orden por usuario. Al volver se actualiza Inicio.',
    ),
  ],
  'initial_setup': [
    GuideStep(
      'title',
      'Empieza sin duplicar saldos',
      'Este recorrido organiza los registros iniciales. Puedes usarlo también si ya tienes datos: revísalos antes de agregar más.',
    ),
    GuideStep(
      'progress',
      'Continúa donde quedaste',
      'Son cinco pasos y el avance se guarda por usuario en este dispositivo. No obliga a cambiar tus registros.',
    ),
    GuideStep(
      'instructions',
      'Lee y abre el módulo',
      'Cada paso explica qué registrar como saldo, deuda o movimiento. Los botones abren las pantallas existentes; al volver no se marca el paso automáticamente.',
    ),
    GuideStep(
      'confirm',
      'Confirma tu revisión',
      'Marca la casilla cuando hayas revisado, o si no necesitas ese módulo. Después continúa. Finalizar confirma la revisión, no hace una conciliación.',
    ),
    GuideStep(
      'help',
      'Consulta los ejemplos',
      'Aquí puedes leer cómo evitar repetir ingresos, compras, cuotas o pagos.',
    ),
  ],
  'attachments': [
    GuideStep(
      'title',
      'Tus documentos reunidos',
      'Esta pantalla reúne los adjuntos accesibles de tus módulos. Conserva los permisos de las cuentas compartidas.',
    ),
    GuideStep(
      'filters',
      'Encuentra un comprobante',
      'Busca por nombre, concepto o cuenta. Debajo elige módulo, tipo y orden por fecha o tamaño. Termina o pausa el recorrido antes de usar los filtros.',
    ),
    GuideStep(
      'files',
      'Consulta antes de eliminar',
      'Toca Previsualizar para abrir el archivo o descargarlo. Eliminar requiere confirmación, es permanente y conserva el registro financiero. Los archivos protegidos muestran Solo lectura.',
    ),
    GuideStep(
      'help',
      'Revisa el alcance del espacio',
      'Los totales corresponden a los archivos que puedes consultar, no a toda la cuota de Supabase. Aquí tienes el manual de lectura y este recorrido.',
    ),
  ],
  'username_login': [
    GuideStep(
      'username',
      'Un nombre único para entrar',
      'No es el nombre del perfil. Usa letras a-z sin tildes, números y guion bajo, de 3 a 30 caracteres, empezando con letra. Las mayúsculas no crean un nombre diferente.',
    ),
    GuideStep(
      'enabled',
      'Decide si quieres habilitarlo',
      'Al activar, podrás entrar con usuario y la misma contraseña. Al desactivar, el correo sigue funcionando y el nombre permanece reservado.',
    ),
    GuideStep(
      'save',
      'Guarda antes de probar',
      'Guardar confirma si está disponible. Después de terminar el recorrido puedes cerrar sesión y probarlo. Si el servidor aún no está configurado, entra con el correo.',
    ),
    GuideStep(
      'help',
      'Tu correo sigue siendo necesario',
      'No cambia la confirmación o recuperación por correo. Si cambias el nombre, el anterior deja de identificar tu cuenta. Lee aquí cómo cambiarlo o desactivarlo.',
    ),
  ],
  'appearance': [
    GuideStep(
      'title',
      'Tu estilo',
      'Esta pantalla reúne colores, tipografía y movimiento. Los cambios se guardan en este dispositivo.',
    ),
    GuideStep(
      'palette',
      'Elige tu color',
      'Escoge la paleta que te resulte más cómoda. Los estados financieros conservan colores reconocibles.',
    ),
    GuideStep(
      'reading',
      'Lectura cómoda',
      'Ajusta fuente, tamaño y controles compactos. Los resúmenes destacan sus importes y no reducen la letra por usar filas compactas. El texto también respeta la accesibilidad del dispositivo. Si algo sigue pequeño, elige Grande o Más grande y revisa la vista previa.',
    ),
    GuideStep(
      'motion',
      'Movimiento a tu gusto',
      'Animaciones suaves añade transiciones breves. Desactívalas si prefieres una interfaz sin esas transiciones; reducir movimiento del dispositivo siempre tiene prioridad.',
    ),
    GuideStep(
      'preview',
      'Comprueba la apariencia',
      'Revisa importes, textos y estados antes de salir. Los importes se muestran directamente, sin contadores animados.',
    ),
  ],
  'dashboard': [
    GuideStep(
      'menu',
      'Todo comienza en el menú',
      'Desde aquí abres Mi dinero, Movimientos, Planificación y Análisis, además de Notas y Configuración. Categorías, reglas, importación, sincronización e historial de cambios están en Configuración → Organización y mantenimiento. Durante el recorrido los controles están bloqueados. Pulsa Terminar o Pausar para usarlos.',
    ),
    GuideStep(
      'period',
      'Elige qué quieres revisar',
      'Estas fechas afectan los análisis que indican ese período. Las gráficas semanales tienen mes y moneda propios; los saldos actuales no se limitan al período.',
    ),
    GuideStep(
      'metrics',
      'Tu situación financiera',
      'Lee la etiqueta y el período de cada importe. Saldo registrado y su desglose usan los saldos visibles por cuenta, con la misma presentación a dos decimales que Cuentas y efectivo. El cambio de moneda no amplifica fracciones que se muestran como cero. Una transferencia entre tus cuentas no es consumo.',
    ),
    GuideStep(
      'financial_status',
      'Lee el resultado de tus cuentas',
      'Así van tus finanzas usa ingresos y gastos de cuentas y efectivo. Puedes ordenar u ocultar este bloque por separado en Configuraciones → Inicio y recordatorios.',
    ),
    GuideStep(
      'weekly',
      'Consulta un mes y abre sus barras',
      'Elige el mes y la moneda de esta gráfica. Toca una barra después del recorrido para revisar exactamente sus movimientos.',
    ),
    GuideStep(
      'payments',
      'Distingue pagos de consumo',
      'Esta gráfica muestra pagos a deudas y cuotas o tarjetas según su selector. Revisa el alcance para no confundir una salida de dinero con una compra nueva.',
    ),
    GuideStep(
      'cards',
      'Compara tus tarjetas',
      'Revisa banco, límite, uso y disponible estimado. La moneda de este bloque convierte la presentación sin cambiar las deudas originales.',
    ),
    GuideStep(
      'upcoming',
      'Próximos pagos',
      'Revisa concepto, banco, moneda y vencimiento. Al final de Inicio también tienes prioridad de tarjetas, compras grandes, cobros previstos, cambios en servicios y Lo que necesita atención. Muévelos u ocúltalos en Personalizar Inicio. Toca una compra para ver el original. Para comparar servicios, vincula sus pagos existentes: marcar el mes no basta. Los cobros previstos no son dinero disponible; los avisos de revisión no confirman errores. Abre cada acceso al terminar el recorrido.',
    ),
    GuideStep(
      'help',
      'Siempre puedes volver',
      'Desde ? puedes continuar, empezar de nuevo, leer los pasos de esta pantalla o buscar un tema en el manual completo.',
    ),
  ],
  'accounts': [
    GuideStep(
      'title',
      'Tu dinero por cuenta',
      'Crea una cuenta por banco, efectivo o billetera y respeta la moneda real de cada una.',
    ),
    GuideStep(
      'add',
      'Registrar una cuenta',
      'Este botón abre el formulario. El saldo inicial debe ser lo que tenías antes del primer movimiento que vas a registrar.',
    ),
    GuideStep(
      'wallet',
      'Selecciona una cuenta',
      'Toca una tarjeta para ver sus datos y los movimientos de su mes actual. Cambia el mes desde el bloque inferior, consulta sus totales completos y carga más movimientos cuando lo necesites. Los saldos de arriba conservan apertura, movimientos, transferencias y pagos.',
    ),
    GuideStep(
      'details',
      'Datos y saldo',
      'Arriba tienes movimientos y resumen. En efectivo, saldo, moneda y variación van juntos; debajo, Desglose de efectivo muestra tarjetas con el valor, cantidad y subtotal de cada denominación guardada. Contar efectivo o Actualizar conteo permite revisarlo. Los movimientos no actualizan esas cantidades. Abajo puedes conciliar o editar. En cuentas bancarias, Copiar solo copia los datos para recibir dinero.',
    ),
    GuideStep(
      'help',
      'Revisar antes de ajustar',
      'Si el saldo no coincide con el banco, revisa apertura y movimientos antes de registrar dinero otra vez. Puedes repetir esta guía desde ?.',
    ),
  ],
  'movements': [
    GuideStep(
      'title',
      'Historial de tu dinero',
      'Aquí aparecen ingresos, gastos, transferencias y pagos de otros módulos, según el orden y los filtros de esta vista. La fecha efectiva determina a qué período pertenece cada registro.',
    ),
    GuideStep(
      'filters',
      'Encuentra un registro',
      'Filtra por cuenta, tipo, fechas o texto. La fecha efectiva puede ser anterior al día de registro. Debajo de Filtros, Más opciones reúne importar, reglas, registros sin conexión, revisión, registro rápido y categorías. Carga más resultados cuando lo necesites.',
    ),
    GuideStep(
      'add',
      'Nuevo movimiento',
      'Abre este formulario para ingresos, gastos y transferencias. En el formulario también tendrás una guía de sus campos.',
    ),
    GuideStep(
      'help',
      'Editar y conciliar',
      'Toca un movimiento para ver sus acciones. Conciliar lo protege: primero retira la conciliación para editarlo o eliminarlo. Los pagos de otros módulos se gestionan desde su origen.',
    ),
  ],
  'movement_form': [
    GuideStep(
      'type',
      '¿Qué ocurrió?',
      'Ingreso es dinero que recibes; gasto es un consumo; transferencia mueve dinero entre tus propias cuentas. Este recorrido no guarda nada. Al terminar podrás revisar el formulario y decidir si guardar.',
    ),
    GuideStep(
      'origin',
      'Cuenta de origen',
      'Selecciona la cuenta que recibe el ingreso o desde la que sale el gasto o transferencia. El monto principal usa su moneda. Para ingresos o gastos nuevos puedes repartirlo en categorías junto al campo de importe.',
    ),
    GuideStep(
      'destination',
      '¿A dónde va?',
      'El destino debe ser otra cuenta tuya. Puedes transferir entre cuentas en córdobas o dólares.',
    ),
    GuideStep(
      'amount',
      'Monto que sale o entra',
      'Escribe un importe positivo y con hasta seis decimales. En una transferencia corresponde a lo que sale de origen.',
    ),
    GuideStep(
      'rate',
      'Revisa la conversión',
      'Escribe córdobas por \$1. Por ejemplo, \$10 a tasa 36.50 recibe C\$365.00. Comprueba el monto recibido antes de guardar.',
    ),
    GuideStep(
      'date',
      'Fecha de la operación',
      'Usa la fecha real del movimiento. El historial seguirá mostrando primero los últimos registros ingresados.',
    ),
    GuideStep(
      'save',
      'Revisión final',
      'Al terminar la guía, revisa tipo, cuentas, monto, tasa y fecha. Solo al tocar Guardar registrarás la operación. Las comisiones bancarias se registran como gasto aparte.',
    ),
  ],
  'card_tools': [
    GuideStep(
      'mode',
      'Una tarea a la vez',
      'Elige pagos sin aplicar, fechas/cortes, cuotas por terminar, cargos recurrentes, comprobantes o condiciones. Solo se carga la sección abierta.',
    ),
    GuideStep(
      'period',
      'Comprueba el alcance',
      'Los importes conservan su moneda. Algunas tareas permiten elegir mes; quita el filtro para revisar más historial. Recurrentes compara hasta 12 meses. Condiciones comienza en la primera instantánea registrada.',
    ),
    GuideStep(
      'scope',
      'Datos confirmados y referencias',
      'Un pago sin corte ya redujo la deuda. Un corte estimado no confirma el del banco. Un cargo parecido no prueba una suscripción ni un error. Lee el alcance antes de actuar.',
    ),
    GuideStep(
      'list',
      'Abre y corrige desde aquí',
      'Vincula pagos existentes de la misma tarjeta y moneda; completa recibos; organiza contabilización y corte confirmado. Cargar 25 más continúa la consulta. Terminar un plan no añade dinero disponible ahora.',
    ),
    GuideStep(
      'help',
      'Consulta cada regla',
      'El manual explica asignaciones a cuotas, comprobantes, coincidencias de cobros y el historial automático de condiciones. No se inventan condiciones anteriores a su instalación.',
    ),
  ],
  'cards': [
    GuideStep(
      'title',
      'Una tarjeta, dos monedas',
      'Una tarjeta puede tener deuda en córdobas y dólares y un límite compartido. La moneda del límite no cambia la moneda de tus deudas.',
    ),
    GuideStep(
      'add',
      'Agregar tarjeta',
      'Registra el límite, las tasas anuales por moneda y la deuda inicial anterior al historial. La terminación no determina las tasas. No incluyas otra vez compras ya registradas.',
    ),
    GuideStep(
      'wallet',
      'Tu tarjetero',
      'Al entrar se selecciona la primera tarjeta del orden visible. Los seis diseños personalizados muestran el Nombre y la terminación guardados, con el resto del número enmascarado. Elige el producto correcto en Personalizar tarjeta. Puedes elegir otra tarjeta para ver sus detalles.',
    ),
    GuideStep(
      'details',
      'Compras, pagos e historial',
      'Las compras aumentan deuda; pagos y reembolsos la reducen. Desde este panel puedes abrir tasa cero e historial. Los movimientos de la tarjeta conservan su estado al subir y bajar; usa Actualizar para consultar novedades.',
    ),
    GuideStep(
      'details',
      'Consulta intereses sin recorrer el historial',
      'Abre Resumen de la tarjeta. Intereses y cargos reúne mes, año e historial. Filtra la moneda o elige fechas personalizadas y toca un importe para ver sus movimientos de 25 en 25. Los bonificables pendientes aparecen aparte. Son cargos registrados: los pagos no se desglosan automáticamente entre capital e intereses.',
    ),
    GuideStep(
      'review_tools',
      'Revisa y organiza sin repetir pagos',
      'Aquí tienes las seis tareas de revisión: pagos sin corte, fechas de contabilización, cuotas por terminar, cargos recurrentes, recibos faltantes e historial automático de límite y condiciones. Entra al terminar este recorrido.',
    ),
    GuideStep(
      'periods',
      'Corte y mínimo',
      'El estado de cuenta tiene moneda, corte, vencimiento, saldo y mínimo propios. Vincular un pago clasifica un pago existente: no debe duplicarlo. Si se pierde la respuesta al guardar, usa Pagos por confirmar para reintentar la misma solicitud.',
    ),
    GuideStep(
      'help',
      'Disponible estimado',
      'También puedes desplegar la comparación anual de intereses, seguros y membresías. Clasifica una membresía al crear o editar una Comisión; los cargos sin clasificar no se adivinan. La tasa del límite sirve para estimar el disponible. En tasa cero usa el modo de registro correcto para no duplicar capital. Cada pantalla tiene ayuda propia.',
    ),
  ],
  'zero': [
    GuideStep(
      'title',
      'Planes tasa cero',
      'Aquí distribuyes una compra en cuotas y controlas lo pendiente sin duplicar la deuda.',
    ),
    GuideStep(
      'explanation',
      'Capital y disponible',
      'El capital pendiente ya forma parte de la deuda según el modo de registro. Las cuotas no vuelven a sumarlo.',
    ),
    GuideStep(
      'add',
      'Registrar el plan',
      'Indica compra, moneda, número de cuotas y las ya pagadas. Compra nueva, incluida y saldo inicial tienen efectos diferentes: lee la explicación del formulario.',
    ),
    GuideStep(
      'voided',
      'Consultar anulados',
      'Este filtro permite revisar planes anulados sin tratarlos como deuda vigente.',
    ),
    GuideStep(
      'help',
      'Aplicar pagos a cuotas',
      'Vincula un pago que ya registraste. No crees otro pago para representar la misma cuota. Si la cuota forma parte del corte, revisa su vínculo con el corte. Archivar ese corte conserva el vínculo; no debe reaparecer como cuota pendiente aparte en Inicio. Anular el corte requiere revisarla otra vez.',
    ),
  ],
  'people': [
    GuideStep(
      'title',
      'Cuentas entre personas',
      'Este módulo lleva una cuenta de compras, pagos y saldos anteriores entre tú y otra persona.',
    ),
    GuideStep(
      'add',
      'Agregar persona',
      'Crea su cuenta para comenzar el historial. No es lo mismo que una cuenta bancaria.',
    ),
    GuideStep(
      'filter',
      'Encuentra la cuenta',
      'Puedes consultar las cuentas activas o archivadas. Abre una persona para ver su saldo y movimientos.',
    ),
    GuideStep(
      'help',
      'Entender el signo',
      'Positivo: tú le debes a esa persona. Negativo: esa persona te debe a ti. El reporte utiliza los nombres para explicar quién paga y quién recibe.',
    ),
  ],
  'person_detail': [
    GuideStep(
      'title',
      'Historial con esta persona',
      'Esta pantalla reúne las operaciones de una sola cuenta con una persona.',
    ),
    GuideStep(
      'balance',
      'Quién debe a quién',
      'El saldo usa las compras y pagos con su signo. Los movimientos en dólares conservan su conversión histórica a córdobas.',
    ),
    GuideStep(
      'add',
      'Registrar una operación',
      'Ingresa compra, pago o saldo anterior y revisa su dirección. No se guardará nada durante la guía.',
    ),
    GuideStep(
      'notes',
      'Lee las notas con espacio',
      'Toca una tarjeta de nota o Leer nota completa. Se abre una vista amplia, sin editar, con desplazamiento, texto seleccionable y controles para ajustar su tamaño. Desde allí puedes abrir adjuntos o editar si tienes permiso.',
    ),
    GuideStep(
      'closures',
      'Cierres acordados',
      'Un cierre guarda una revisión del saldo y protege los movimientos incluidos. Las correcciones posteriores deben respetar ese historial.',
    ),
    GuideStep(
      'help',
      'Exportar y revisar',
      'Desde Exportar puedes generar un estado con nombres, importes con signo y alternativas de pago en córdobas o dólares según la tasa indicada.',
    ),
  ],
  'reports': [
    GuideStep(
      'kind',
      'Elige el reporte',
      'Puedes exportar movimientos, deudas, presupuestos, tarjetas y cuentas con personas. Cada reporte conserva su significado y moneda.',
    ),
    GuideStep(
      'report_filters',
      'Ordena el detalle',
      'En Filtros, usa Orden por fecha: Más recientes primero es el valor inicial. Puedes elegir Más antiguos primero; se aplica a PDF y Excel. Los saldos se calculan antes de ordenar. Si cambias el orden, vuelve a preparar los archivos.',
    ),

    GuideStep(
      'currency',
      'Una o ambas monedas',
      'Elige NIO, USD o ambas. Los totales se presentan separados; no se suman monedas distintas sin una conversión explícita.',
    ),
    GuideStep(
      'person',
      'Cuenta con una persona',
      'Selecciona a la persona y revisa tu nombre. El archivo indicará quién debe pagar y quién recibir.',
    ),
    GuideStep(
      'rate',
      'Alternativas de pago',
      'La tasa de pago convierte el saldo completo a dólares para presentar una alternativa al pago en córdobas. No cambia las tasas históricas.',
    ),
    GuideStep(
      'prepare',
      'Prepara los archivos',
      'Primero genera PDF y Excel. Preparar un reporte no registra pagos ni modifica saldos.',
    ),
    GuideStep(
      'files',
      'Descargar o compartir',
      'Después de prepararlo, estos controles permiten guardar o compartir. En Safari usa HTTPS; si el navegador no admite compartir archivos, usa Descargar.',
    ),
  ],
  'debts': [
    GuideStep(
      'title',
      'Lo que debes',
      'Registra préstamos y obligaciones con instituciones o personas, en su moneda real.',
    ),
    GuideStep(
      'summary',
      'Capital pendiente',
      'Aquí se resume el capital. Las cuotas programadas pueden incluir intereses y no se suman otra vez al capital.',
    ),
    GuideStep(
      'search',
      'Encuentra una deuda',
      'Busca por descripción o acreedor y usa los filtros de estado.',
    ),
    GuideStep(
      'add',
      'Nueva deuda',
      'Al registrar revisa importe, moneda, acreedor y vencimiento. Los abonos distinguen capital, intereses, seguro y otros cargos. Usar gasto existente abre una búsqueda por páginas. Si se interrumpe el guardado, usa Pagos por confirmar; no registres otro abono. La pantalla muestra dos decimales y conserva el importe exacto.',
    ),
    GuideStep(
      'help',
      'Pagos y cuotas',
      'Gestiona los abonos desde la deuda. Vincular un abono a una cuota clasifica ese abono; no debe crear otra salida de dinero.',
    ),
  ],
  'receivables': [
    GuideStep(
      'title',
      'Dinero que te deben',
      'Este módulo registra préstamos que tú entregaste y sus recuperaciones.',
    ),
    GuideStep(
      'summary',
      'Lo pendiente por cobrar',
      'El capital entregado disminuye con los cobros vigentes. Los intereses cobrados se distinguen del capital recuperado.',
    ),
    GuideStep(
      'search',
      'Busca a la persona',
      'Filtra por persona, descripción o estado para encontrar el préstamo.',
    ),
    GuideStep(
      'add',
      'Registrar dinero prestado',
      'Indica origen y moneda. Si el módulo ya aplica el cobro a tu cuenta, no vuelvas a ingresarlo manualmente.',
    ),
    GuideStep(
      'help',
      'Revisar o corregir',
      'Anular conserva el historial. Eliminar retira el registro bajo las condiciones que muestre la app. La guía no ejecuta ninguna de esas acciones.',
    ),
    GuideStep(
      'summary',
      'Resumen de cobros por persona',
      'Despliega el resumen para ver capital recuperado, intereses, pendiente y vencido. Elige el mes de cobros y carga otras personas de 25 en 25. Las monedas se mantienen separadas y las conversiones incompletas requieren revisión.',
    ),
  ],
  'budgets': [
    GuideStep(
      'title',
      'Planifica tus gastos',
      'Un presupuesto compara el gasto neto de una categoría con el límite en su moneda y período de vigencia.',
    ),
    GuideStep(
      'month',
      'Mes a revisar',
      'Cambia el mes para consultar sus límites y gastos. No modifica movimientos históricos.',
    ),
    GuideStep(
      'add',
      'Crear un presupuesto',
      'Selecciona categoría, moneda y límite. Crear el presupuesto no retira dinero de tus cuentas.',
    ),
    GuideStep(
      'help',
      'Interpretar el disponible',
      'Disponible es límite menos gasto neto de esa categoría. Las devoluciones reducen el gasto; NIO y USD permanecen separados.',
    ),
  ],
  'settings': [
    GuideStep(
      'quick_actions',
      'Elige tus accesos de Inicio',
      'En Personalización puedes agregar, quitar y ordenar cada botón. Para cambiar la posición del bloque completo usa Personalizar Inicio.',
    ),
    GuideStep(
      'initial_setup',
      'Configuración inicial guiada',
      'En el acceso superior revisa saldos iniciales, tarjetas y deudas. El recorrido conserva el avance en este dispositivo y no duplica datos automáticamente.',
    ),
    GuideStep(
      'categories',
      'Organización y mantenimiento',
      'Categorías, reglas, importación, sincronización e historial de cambios se abren desde este grupo. Se retiraron del menú lateral para simplificarlo; sus datos y permisos no cambian.',
    ),

    GuideStep(
      "title",
      "Ajustes por sección",
      "Configuración tiene un acceso inicial compacto y cinco grupos de ajustes. En PC usa dos columnas independientes, sin reservar la altura de las tarjetas vecinas. En móvil o con texto grande pasa a una columna.",
    ),
    GuideStep(
      "appearance",
      "Apariencia",
      "Ajusta colores, fuente, tamaño y Animaciones suaves.",
    ),
    GuideStep(
      "personal_home",
      "Tu pantalla principal",
      "Elige secciones, orden y recordatorios.",
    ),
    GuideStep("menu", "Tu menú", "Muestra solo las funciones que utilizas."),
    GuideStep(
      "rate",
      "Tasa general",
      "Abre la tasa de cambio para configurar córdobas por dólar.",
    ),
    GuideStep(
      "denominations",
      "Billetes y monedas",
      "Edita tus denominaciones de efectivo por moneda sin alterar conteos guardados.",
    ),
    GuideStep(
      "notifications",
      "Notificaciones",
      "Configura horario, navegador y privacidad.",
    ),
    GuideStep(
      'attachments',
      'Administra tus adjuntos',
      'En Avisos y datos, Adjuntos reúne archivos accesibles, filtros, tamaño, previsualización y eliminación con confirmación. No elimina los registros financieros.',
    ),
    GuideStep(
      "backup",
      "Tus copias de datos",
      "Abre las opciones de respaldo y restauración.",
    ),
    GuideStep("profile", "Tu acceso", "Nombre, correo y contraseña."),
    GuideStep(
      "manual",
      "Manual completo",
      "Busca una tarea y lee sus instrucciones.",
    ),
    GuideStep(
      "help",
      "Ayuda de esta pantalla",
      "Termina la guía para utilizar un botón.",
    ),
  ],
  'account_form': [
    GuideStep(
      'name',
      'Identifica la cuenta',
      'Escribe un nombre que te permita distinguir banco y moneda.',
    ),
    GuideStep(
      'currency',
      'Moneda real',
      'Elige la moneda de la cuenta. No uses este campo para convertir su saldo.',
    ),
    GuideStep(
      'opening',
      'Saldo antes del historial',
      'Registra lo que tenías antes del primer movimiento que ingresarás. No sumes otra vez ingresos que ya registraste.',
    ),
    GuideStep(
      'number',
      'Datos para copiar',
      'Número de cuenta, titular e IBAN son datos para compartir instrucciones bancarias. Revisa el formato de tu banco.',
    ),
    GuideStep(
      'save',
      'Guardar solo cuando revises',
      'Al terminar el recorrido revisa los campos y pulsa Guardar. La guía no crea cuentas.',
    ),
  ],
  'card_form': [
    GuideStep(
      'name',
      'Nombre de tu tarjeta',
      'Usa un nombre que distinga banco, producto y tarjeta. Los últimos cuatro dígitos son opcionales.',
    ),
    GuideStep(
      'currency',
      'Moneda del límite',
      'El límite es compartido entre las deudas NIO y USD. Esta moneda solo indica cómo se expresa el límite.',
    ),
    GuideStep(
      'limit',
      'Límite total',
      'Introduce el límite que informa el banco en la moneda elegida.',
    ),
    GuideStep(
      'rate',
      'Disponible estimado',
      'Esta tasa se usa para estimar el uso del límite compartido; no convierte tus deudas.',
    ),
    GuideStep(
      'opening',
      'Deuda previa',
      'Ingresa lo que debías antes del historial, en cada moneda. Los movimientos existentes se suman a estos valores.',
    ),
    GuideStep(
      'save',
      'Revisa antes de guardar',
      'Comprueba límite, tasa, saldos iniciales y fechas de corte y pago. La guía no modifica la tarjeta.',
    ),
  ],
  'person_form': [
    GuideStep(
      'kind',
      'Tipo de operación',
      'Distingue compra, pago y saldo anterior. Cada uno tiene un efecto específico en la cuenta.',
    ),
    GuideStep(
      'direction',
      'Elige quién y el efecto',
      'Positivo: aumenta lo que tú debes. Negativo: aumenta lo que la otra persona te debe. Revisa los nombres del selector.',
    ),
    GuideStep(
      'currency',
      'Moneda original',
      'Selecciona la moneda en la que ocurrió el movimiento.',
    ),
    GuideStep(
      'amount',
      'Importe positivo',
      'Escribe el monto sin signo; el selector de quién/efecto determina si suma o resta.',
    ),
    GuideStep(
      'rate',
      'Conversión histórica',
      'Para USD guarda la tasa de ese movimiento. No se reemplazará por la tasa general al generar reportes.',
    ),
    GuideStep(
      'save',
      'Confirmación final',
      'Revisa quién compró o pagó, moneda, tasa y fecha antes de guardar. La guía no registra movimientos.',
    ),
  ],
  'zero_form': [
    GuideStep(
      'mode',
      'Origen del plan',
      'Compra nueva agrega la compra; YA incluido evita duplicar deuda; NO incluido incorpora solo lo pendiente. Elige según lo que ya existe en la tarjeta.',
    ),
    GuideStep(
      'original_amount',
      'Monto completo de la compra',
      'Indica el valor original, aunque ya hayas pagado algunas cuotas.',
    ),
    GuideStep(
      'total_installments',
      'Cuotas totales',
      'Escribe el número total contratado, incluyendo las cuotas ya pagadas.',
    ),
    GuideStep(
      'historical_paid',
      'Cuotas ya pagadas',
      'Cuenta solo las cuotas completas pagadas antes de registrarlo en la app.',
    ),
    GuideStep(
      'save',
      'Revisar y guardar',
      'Comprueba moneda, importe, cuotas y fechas. Las explicaciones del formulario describen el efecto de esta operación. La guía no guarda ni aplica pagos.',
    ),
  ],

  'statements': [
    GuideStep(
      'title',
      'Cortes y pagos',
      'Cada corte pertenece a una tarjeta, moneda y fecha. No es lo mismo que la deuda actual de la tarjeta.',
    ),
    GuideStep(
      'explanation',
      'Copia lo que dice el banco',
      'Saldo y mínimo deben coincidir con el estado de cuenta. Registrar el corte no vuelve a cargar la deuda.',
    ),
    GuideStep(
      'add',
      'Registrar nuevo corte',
      'Indica moneda, fecha de corte, vencimiento, saldo y mínimo. Luego revisa antes de guardar.',
    ),
    GuideStep(
      'history',
      'Consultar el historial',
      'Pulsa Historial y filtra por mes y año. En Ver detalle y pagos, consulta Intereses y cargos cobrados por moneda: conceptos, comprobantes, filtro por tipo y total del período. Verifica las fechas o usa Ajustar período. Archivos del corte conserva el documento original.',
    ),
    GuideStep(
      'help',
      'Aplicar un pago o una reversión',
      'Vincular un pago existente no crea otro débito. Una reversión puede bajar saldo y mínimo según lo que aplicó el banco.',
    ),
  ],
  'card_history': [
    GuideStep(
      'title',
      'Historial de la tarjeta',
      'Comprueba la fecha efectiva y los filtros. Esta vista puede ordenar por ingreso del registro o por fecha de operación según el alcance seleccionado.',
    ),
    GuideStep(
      'currency',
      'Elige las monedas que quieres revisar',
      'Puedes consultar córdobas, dólares o ambas. El signo indica si aumenta o reduce la deuda.',
    ),
    GuideStep(
      'state',
      'Vigentes y anulados',
      'Los anulados conservan el historial pero no se consideran deuda vigente.',
    ),
    GuideStep(
      'type',
      'Encuentra el movimiento',
      'Filtra compras, pagos, reembolsos, comisiones o intereses.',
    ),
    GuideStep(
      'help',
      'Corregir un pago',
      'Un pago puede distinguir monto aplicado a la tarjeta y débito bancario. Revisa moneda y tasa al editarlo; sus vínculos pueden limitar cambios.',
    ),
  ],

  "recurring": [
    GuideStep(
      "title",
      "Gastos mensuales y suscripciones",
      "Planifica tus servicios y distingue previsión de movimiento contable.",
    ),
    GuideStep(
      "overview",
      "1. Elige el mes",
      "Consulta pendientes y pagados del mes seleccionado. Usa los filtros para incluir servicios pausados o fuera del mes cuando quieras revisarlos.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "categories": [
    GuideStep(
      'title',
      'Categorías desde Configuración',
      'Entra por Configuración → Organización y mantenimiento. La pantalla abre con Activas seleccionadas; en Estado puedes cambiar a Todas o Inactivas. Crear y Editar guardan nombre, icono y color; al editar se conserva el tipo. Si cambió la sesión, vuelve a abrir el formulario.',
    ),
    GuideStep(
      "title",
      "Categorías",
      "Organiza tus ingresos y gastos para encontrar y comparar consumos.",
    ),
    GuideStep(
      "overview",
      "1. Crea una categoría",
      "Elige nombre y tipo de ingreso o gasto. Usa nombres que te permitan clasificar el mismo concepto de forma consistente.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "debt_payments": [
    GuideStep(
      "title",
      "Historial de abonos",
      "Revisa qué pagaste y corrige un abono sin repetir el débito.",
    ),
    GuideStep(
      "overview",
      "1. Revisa el desglose",
      "El total del abono incluye capital, intereses, seguro y otros cargos. Solo el capital reduce el principal pendiente.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "debt_installments": [
    GuideStep(
      "title",
      "Cuotas de préstamos",
      "Organiza vencimientos y aplica abonos existentes a cada cuota.",
    ),
    GuideStep(
      "overview",
      "1. Revisa el plan",
      "Comprueba monto, moneda y fecha de cada cuota. La suma de cuotas puede diferir del capital por intereses u otros cargos.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "card_payments": [
    GuideStep(
      "title",
      "Hoja de pagos de tarjetas",
      "Revisa los pagos de las tarjetas desde un solo lugar.",
    ),
    GuideStep(
      "overview",
      "Ordena antes de comparar",
      "La hoja comienza por banco, de A a Z. Elige pago más alto o más bajo para ordenar por saldo o mínimo pendiente, con una moneda de comparación. Esa conversión es solo una referencia: los pagos mantienen su moneda original. Sin tasa o datos suficientes, la tarjeta queda al final. Cambiar filtros no descarga otra vez los movimientos.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "personal_home": [
    GuideStep(
      "title",
      "Orden de Inicio y recordatorios",
      "Personaliza qué ves y qué compromisos quieres revisar.",
    ),
    GuideStep(
      "order",
      "Elige la posición",
      "Arrastra desde el asa o elige Posición en el desplegable de cada sección. Los resúmenes nuevos, incluidos Hasta tu próximo ingreso, Qué cambió y Pendientes por revisar, se añaden al final y se pueden mover u ocultar. Guarda para aplicar la distribución.",
    ),
    GuideStep(
      "reminder_options",
      "Configura qué recordar",
      "Activa los tipos que te interesan, los días de anticipación y si quieres incluir vencidos. Estos filtros también se usan para el resumen de notificaciones web.",
    ),
    GuideStep(
      "save",
      "Guarda antes de salir",
      "Cuando termines el recorrido, pulsa Guardar para aplicar orden, visibilidad y recordatorios.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "notifications": [
    GuideStep(
      "title",
      "Activa avisos con privacidad",
      "Este recorrido explica la configuración; no pide permisos ni envía pruebas por ti.",
    ),
    GuideStep(
      "browser",
      "Primero autoriza este navegador",
      "Al terminar el recorrido, pulsa Activar este navegador y acepta el permiso. Desvincular detiene los avisos para este navegador.",
    ),
    GuideStep(
      "delivery",
      "Activa el envío",
      "Este interruptor permite enviar a tus navegadores activados. Los tipos y la anticipación se configuran en Inicio y recordatorios.",
    ),
    GuideStep(
      "hour",
      "Elige la hora del resumen",
      "El resumen conserva una sola entrega diaria. Reparte los pendientes entre vencidos, hoy y próximos días; la hora no es una alarma exacta al minuto.",
    ),
    GuideStep(
      "timezone",
      "Confirma la zona horaria",
      "Para Nicaragua usa America/Managua. La hora elegida se interpreta en esta zona, no en la del servidor.",
    ),
    GuideStep(
      "privacy",
      "Protege la pantalla bloqueada",
      "Deja Mostrar conceptos, montos y fechas desactivado si prefieres ver solo cantidades por tipo y urgencia. La vista previa te muestra el resultado.",
    ),
    GuideStep(
      "save",
      "Guarda estas preferencias",
      "Guardar aplica envío, hora, zona y privacidad. No basta con dar permiso al navegador.",
    ),
    GuideStep(
      "test",
      "Prueba una sola vez",
      "Después de guardar puedes enviar una prueba. El límite es de tres intentos por hora, aunque alguno falle. Revisa el error antes de repetir.",
    ),
    GuideStep(
      "help",
      "Si no llega un aviso",
      "Lee los pasos de esta pantalla para revisar permisos, filtros y entrega. El sistema o el navegador pueden limitar los avisos cuando están detenidos.",
    ),
  ],

  "reminders": [
    GuideStep(
      "title",
      "Recordatorios pendientes",
      "Consulta compromisos que siguen pendientes con tus filtros actuales.",
    ),
    GuideStep(
      "overview",
      "1. Revisa lo que falta",
      "Se muestran los tipos, anticipación y vencidos que elegiste en Inicio y recordatorios. Una lista vacía puede indicar que no hay pendientes o que tus filtros los excluyen.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "quick_templates": [
    GuideStep(
      "title",
      "Registro rápido",
      "Reutiliza cuenta, categoría y descripción de movimientos frecuentes.",
    ),
    GuideStep(
      "overview",
      "1. Guarda una plantilla",
      "Prepara una operación frecuente con los datos que quieras reutilizar. Crear la plantilla no registra un movimiento ni cambia saldos.",
    ),
    GuideStep(
      "help",
      "Revisa el procedimiento completo",
      "En este botón encontrarás los pasos de esta pantalla y el manual con buscador. Pausa o termina el recorrido para usar los controles; la guía no crea, modifica ni elimina registros.",
    ),
  ],

  "reconciliation": [
    GuideStep(
      "title",
      "Compara a la misma fecha",
      "El saldo registrado y el del banco deben referirse a la misma cuenta, moneda y fecha.",
    ),
    GuideStep(
      "actual",
      "Escribe el saldo real",
      "Usa el saldo contable del banco o el efectivo contado. No mezcles retenciones pendientes con saldo contable.",
    ),
    GuideStep(
      "movements",
      "Explica la diferencia",
      "Al terminar el recorrido abre los movimientos de esa cuenta. Busca apertura incorrecta, registros faltantes, duplicados y pagos vinculados.",
    ),
    GuideStep(
      "save",
      "Guarda la revisión",
      "Guardar conserva la comparación y tus notas. No crea automáticamente un ingreso o gasto para tapar la diferencia.",
    ),
    GuideStep(
      "help",
      "Revisa antes de ajustar",
      "Leer los pasos explica la diferencia entre conciliar un saldo y marcar un movimiento como conciliado.",
    ),
  ],

  "notes": [
    GuideStep(
      "title",
      "Tus apuntes organizados",
      "En pantalla amplia el listado queda a la izquierda y la hoja a la derecha. En móvil abres una nota para editarla.",
    ),
    GuideStep(
      "add",
      "Crea una nota cuando termines",
      "Este botón prepara una nota nueva. La guía no crea ni guarda notas.",
    ),
    GuideStep(
      "overview",
      "Selecciona, escribe y da formato",
      "Abre una nota del listado. Selecciona texto y usa negrita, color y tamaño; revisa y guarda antes de salir.",
    ),
    GuideStep(
      "help",
      "Cambios sin guardar",
      "Si aparece una confirmación al salir, decide si quieres guardar o descartar. La ayuda de lectura explica también cómo eliminar una nota.",
    ),
  ],

  "statistics": [
    GuideStep(
      "title",
      "Estadísticas",
      "Además de Evolución, Resumen, Gastos y Deudas, abre Entiende tus números para consultar las siete explicaciones nuevas.",
    ),
    GuideStep(
      "overview",
      "1. Elige qué quieres entender",
      "En Entiende tus números usa el selector Resumen. También están Uso del ingreso y Gastos que están creciendo; este último compara tres meses completos y permite abrir movimientos por categoría y mes. Cada panel tiene su mes y moneda. Cuentas conserva la moneda original; tarjetas muestra la situación actual. Compara períodos con igual alcance.",
    ),
    GuideStep(
      "overview",
      "2. Abre los detalles",
      "Toca una fecha del calendario para consultar los movimientos originales y cargar 25 más. En patrimonio, toca una captura para ver sus componentes; los meses sin capturas no se inventan. Ver cómo se calcula explica cada regla.",
    ),
    GuideStep(
      "overview",
      "3. También en Inicio",
      "Comparación mensual, patrimonio y calendario aparecen al final de Inicio. Puedes cambiar su posición y visibilidad en Configuración > Personalizar Inicio sin perder tu orden anterior.",
    ),
    GuideStep(
      "help",
      "Consulta el manual",
      "Revisa tasas faltantes, costos de préstamos, flotantes y diferencias entre resultado financiero y cambio del saldo. La guía no modifica datos.",
    ),
  ],
  "tools_import": [
    GuideStep(
      "intro",
      "Importar movimientos bancarios",
      "Carga CSV o Excel sin volver a escribir cada movimiento. Usa CSV UTF-8 o XLSX, con encabezados en la primera fila. Hasta 1,000 movimientos y 5 MB. En Excel elige una hoja y convierte fórmulas a valores. Importa una sola cuenta y moneda por archivo.",
    ),
    GuideStep(
      "controls",
      "2. Asigna las columnas",
      "Selecciona cuenta, fecha, importe, descripción y referencia. Opcionalmente valida la columna de moneda. Elige explícitamente día/mes/año, mes/día/año o ISO y el separador decimal real. Cambiar el separador CSV exige abrir el archivo de nuevo.",
    ),
    GuideStep(
      "results",
      "3. Revisa los signos",
      "Puedes usar importes con signo, todos ingresos, todos gastos, o columnas separadas de cargos y abonos positivos. No incluyas pagos de tarjeta, préstamos ni transferencias: usa sus módulos para vincularlos correctamente.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_rule": [
    GuideStep(
      "intro",
      "Reglas de categoría",
      "Sugiere categorías según la descripción, sin cambiar el importe. Pulsa Añadir, escribe un nombre y al menos dos letras que deba contener la descripción. Elige ingreso o gasto y una categoría activa del mismo tipo.",
    ),
    GuideStep(
      "controls",
      "2. Decide la prioridad",
      "Se usa la primera coincidencia: la regla creada o editada más recientemente. Las mayúsculas no cambian el resultado. Una categoría elegida manualmente tiene prioridad.",
    ),
    GuideStep(
      "results",
      "3. Dónde se aplica",
      "La importación y el registro pendiente preparan la categoría antes de confirmar. En el formulario normal pulsa Aplicar categoría sugerida por regla. No se reclasifica el historial automáticamente.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_split": [
    GuideStep(
      "type",
      "Elige ingreso o gasto",
      "La distribución se ofrece para movimientos nuevos de cuentas y efectivo. No crea varios débitos.",
    ),
    GuideStep(
      "origin",
      "Selecciona la cuenta",
      "La cuenta determina la moneda del importe y sus partes.",
    ),
    GuideStep(
      "amount",
      "Escribe el total",
      "Usa el importe completo del movimiento. El reparto debe coincidir exactamente con él.",
    ),
    GuideStep(
      "split",
      "Reparte las categorías",
      "Activa Dividir en categorías y completa entre 2 y 30 partes positivas. Revisa la diferencia por distribuir.",
    ),
    GuideStep(
      "save",
      "Confirma una sola vez",
      "Guardar envía una sola operación. Si falla la respuesta, recupera el pendiente desde el menú Movimientos antes de volver a registrarlo.",
    ),
    GuideStep(
      "help",
      "Vuelve a los pasos",
      "La guía no guarda movimientos. Desde ? puedes leer ejemplos y qué hacer con un envío interrumpido.",
    ),
  ],
  "tools_backup": [
    GuideStep(
      "intro",
      "Respaldar y restaurar tus datos",
      "Recupera registros y comprobantes propios desde un ZIP privado. Sincroniza los pendientes locales. El respaldo financiero se obtiene en una misma consulta; los comprobantes se descargan después. Evita cambiarlos mientras termina. Límite: 20 MB de datos y 100 MB de adjuntos; si se supera, no se genera una copia parcial.",
    ),
    GuideStep(
      "controls",
      "2. Descarga el ZIP",
      "Pulsa Descargar respaldo completo. Incluye registros financieros, notas, planificación, herramientas, configuraciones personales y comprobantes propios. Guárdalo en privado: contiene datos personales legibles.",
    ),
    GuideStep(
      "results",
      "3. Qué queda fuera",
      "No incluye contraseñas, sesiones, permisos para compartir, suscripciones push, claves del servidor ni pendientes locales. Tampoco configura un proyecto Supabase nuevo. No reemplaza las copias administrativas del servidor.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_networth": [
    GuideStep(
      "intro",
      "Patrimonio histórico",
      "Mide la posición financiera con capturas reales desde hoy. Suma cuentas, bienes estimados, capital por cobrar y saldo neto con personas; resta tarjetas y capital de préstamos. Un saldo a favor en tarjeta reduce esa deuda. Mantiene dólares y córdobas separados; no usa límites de tarjeta como activos.",
    ),
    GuideStep(
      "controls",
      "2. Añade bienes",
      "En Mis bienes y activos registra un valor estimado de carro, propiedad u otra inversión. No repitas dinero de cuentas, tarjetas ni préstamos por cobrar: ya se incluyen. Actualiza las estimaciones cuando cambien.",
    ),
    GuideStep(
      "results",
      "3. Guarda la captura",
      "Pulsa Guardar situación de hoy. Puede actualizar la captura de ese mismo día y moneda, sin crear otra. No se inventa patrimonio pasado ni se reconstruye con saldos de hoy.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_asset": [
    GuideStep(
      "intro",
      "Bienes y activos estimados",
      "Añade valores que todavía no están en tus cuentas. Escribe nombre, moneda y valor actual. Esto no crea un ingreso ni una compra.",
    ),
    GuideStep(
      "controls",
      "2. Evita contar dos veces",
      "No registres como bien una cuenta bancaria, préstamo por cobrar o saldo de tarjeta: el patrimonio ya los incorpora.",
    ),
    GuideStep(
      "results",
      "3. Mantén el valor actual",
      "Actualiza la estimación cuando corresponda. Las capturas previas del patrimonio mantienen su historia.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_envelope": [
    GuideStep(
      "intro",
      "Presupuesto por sobres",
      "Conserva asignaciones y sobrantes entre meses sin crear dinero. Elige una categoría de gasto, moneda y fecha de inicio. Solo puede existir un sobre por categoría y moneda para no asignar el mismo gasto dos veces.",
    ),
    GuideStep(
      "controls",
      "2. Asigna dinero real",
      "Total asignado acumulado es todo lo que has separado desde la fecha de inicio. Si asignaste 100 y agregas 50 después, edita a 150. No es una nueva asignación mensual automática. Se verifica que los disponibles de sobres no superen cuentas menos reservas de metas.",
    ),
    GuideStep(
      "results",
      "3. Se descuenta el gasto confirmado",
      "Disponible = asignado acumulado menos gasto neto desde la fecha de inicio. Incluye compras de cuentas y tarjetas de la misma moneda, devoluciones y partes de compras divididas. Las comisiones de retiro cuentan como gasto; el capital y pagos de tarjeta no se vuelven a descontar.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_favorite": [
    GuideStep(
      "intro",
      "Reportes favoritos",
      "Reabre gráficas con sus filtros guardados. En las gráficas de evolución de Estadísticas o Mis cuentas pulsa el marcador. Se guardan origen, tipo, entidad, moneda, fechas, agrupación y acumulado.",
    ),
    GuideStep(
      "controls",
      "2. Abre el reporte",
      "Ve a Análisis → Reportes favoritos y toca su nombre. Consulta datos actuales con los filtros guardados; toca la línea para ver los movimientos. No es una captura estática.",
    ),
    GuideStep(
      "results",
      "3. Fechas y entidades",
      "Las fechas guardadas son fijas. Si creas uno desde Nuevo reporte, se abre el mes actual con todas las entidades. Si una cuenta ya no existe, la vista vuelve a todas: revisa el selector antes de comparar.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "tools_offline": [
    GuideStep(
      "intro",
      "Registro sin conexión y sincronización",
      "Conserva registros locales antes de confirmarlos en el servidor. Abre Pendientes de sincronizar con conexión al menos una vez. Se guardan cuentas y categorías de tu usuario para completar el formulario cuando la conexión falle. Mantén abierta la app: no se promete un arranque completo sin internet después de cerrarla.",
    ),
    GuideStep(
      "controls",
      "2. Registra un pendiente",
      "Admite ingresos y gastos, incluso con categorías divididas, sin adjuntos. Para transferencias, pagos de préstamo o tarjeta y comprobantes usa sus módulos con conexión. El pendiente no cambia saldos ni reportes hasta confirmarlo.",
    ),
    GuideStep(
      "results",
      "3. Sincroniza al recuperar conexión",
      "Pulsa Sincronizar. Se envían en orden de creación y el servidor valida de nuevo las cuentas y categorías. Un reintento conserva su identificación: una respuesta perdida no duplica el registro. Ante un error se detiene y conserva el pendiente y los siguientes.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos completos",
      "Desde ? puedes leer los límites, ejemplos y qué hacer si falla una operación. La guía no guarda cambios; termínala para usar los controles.",
    ),
  ],
  "planning_cash": [
    GuideStep(
      "title",
      "Disponible y proyección",
      "Este acceso abre el dinero utilizable y la previsión de 30 días. Las metas se abren por separado desde Planificación.",
    ),
    GuideStep(
      "results",
      "Revisa las cifras",
      "Elige moneda y cuentas. Disponible reserva metas y compromisos; Proyección añade expectativas. Los importes desconocidos se indican.",
    ),
    GuideStep(
      "controls",
      "Registra una expectativa",
      "Nueva previsión no registra dinero real: sirve para anticipar ingresos o salidas.",
    ),
    GuideStep(
      "help",
      "Consulta los cálculos",
      "Aquí puedes leer qué incluye cada cálculo y repetir el recorrido.",
    ),
    GuideStep(
      'results',
      'Pagos del próximo mes',
      'En Disponible despliega Próximo mes: pagos e ingresos previstos. Distingue obligaciones registradas, previsiones manuales e importes desconocidos. Gastos fijos y suscripciones quedan fuera de esta proyección y se gestionan aparte. Los ingresos previstos no se suman al saldo actual.',
    ),
  ],

  "planning_goals": [
    GuideStep(
      "title",
      "Tus metas directamente",
      "Este acceso abre tus objetivos de ahorro sin pasar por disponible o proyección.",
    ),
    GuideStep(
      "results",
      "Revisa tus objetivos",
      "Consulta progreso, plazo, importe apartado y aporte mensual. Las metas archivadas dejan de reservar dinero.",
    ),
    GuideStep(
      "controls",
      "Crea una meta",
      "Nueva meta abre un formulario con importe, fecha y cuenta para el dinero apartado.",
    ),
    GuideStep(
      "help",
      "Evita duplicar reservas",
      "Desde ? puedes leer los pasos antes de asignar dinero o archivar una meta.",
    ),
  ],

  "settings_profile": [
    GuideStep(
      "title",
      "Tu perfil de acceso",
      "Aquí administras los datos de tu usuario.",
    ),
    GuideStep(
      "profile",
      "Elige qué cambiar",
      "Debajo encontrarás nombre, correo y contraseña. Cada acción tiene su propio formulario y confirmación.",
    ),
    GuideStep(
      "help",
      "Consulta los pasos",
      "Puedes repetir el recorrido o leer la ayuda sin modificar tus datos.",
    ),
  ],

  "settings_rate": [
    GuideStep(
      "title",
      "Tasa general",
      "Indica córdobas por dólar para las conversiones que usan la tasa de la app.",
    ),
    GuideStep(
      "rate",
      "Escribe la tasa real",
      "Admite hasta seis decimales. No cambia los importes originales de tus movimientos.",
    ),
    GuideStep(
      "save",
      "Confirma el cambio",
      "Guardar tasa actualiza la configuración de tu usuario y vuelve a Inicio.",
    ),
    GuideStep(
      "help",
      "Revisa el alcance",
      "Aquí se explica cuándo se usa la tasa general y cómo conserva las monedas originales.",
    ),
  ],
  "money_review": [
    GuideStep(
      "title",
      "Revisión del mes",
      "Los resultados financieros y el movimiento de dinero son conceptos distintos.",
    ),
    GuideStep(
      "period",
      "Mes y moneda",
      "Elige el mes; la moneda convierte el resultado financiero usando las tasas de operación y, si falta, la general.",
    ),
    GuideStep(
      "figures",
      "Explica los saldos",
      "Despliega cada cuenta para ver saldo inicial del mes, entradas, salidas y saldo final. Usa Conciliar saldo para contrastarlo con el banco.",
    ),
    GuideStep(
      "verify",
      "Comprueba las cifras",
      "Esta acción compara Inicio, categorías y normalización de reporte con la revisión del servidor. No ajusta saldos.",
    ),
    GuideStep(
      "close",
      "Conserva una fotografía",
      "Cuando termine el mes, confirma las advertencias y guarda una versión. Los datos deben seguir siendo los que revisaste.",
    ),
    GuideStep(
      "history",
      "Versiones guardadas",
      "Abre una de las últimas 25 versiones del mes para consultarla o exportarla a PDF.",
    ),
    GuideStep(
      "help",
      "Lee el alcance",
      "Revisa qué incluye cada cifra y los pasos de cierre.",
    ),
  ],
  "financial_audit": [
    GuideStep(
      "title",
      "Cambios confirmados",
      "Solo se registran cambios desde que instalaste la función.",
    ),
    GuideStep(
      "entries",
      "Antes y después",
      "Despliega un registro para consultar los valores exactos y el autor. Los cambios se cargan de 25 en 25.",
    ),
    GuideStep(
      "help",
      "Consulta el alcance",
      "El historial no altera registros. Corrige los datos desde su módulo de origen.",
    ),
  ],
  "menu_preferences": [
    GuideStep(
      "title",
      "Tu menú",
      "Ocultar una opción no elimina datos ni cambia cálculos.",
    ),
    GuideStep(
      "modules",
      "Elige qué mostrar",
      "Marca las funciones que utilizas. Los grupos vacíos desaparecen; Configuración siempre queda accesible.",
    ),
    GuideStep(
      "save",
      "Guarda la selección",
      "Se guarda para tu usuario. Puedes restaurar todas las opciones desde esta misma pantalla.",
    ),
    GuideStep(
      "help",
      "Recuerda el alcance",
      "Esto simplifica el menú lateral; no cambia permisos ni otros accesos.",
    ),
  ],
  "cash_count": [
    GuideStep(
      "title",
      "Tu efectivo por denominación",
      "Este conteo pertenece a la cuenta y moneda seleccionadas.",
    ),
    GuideStep(
      "date",
      "Fecha de comparación",
      "Se compara contra el saldo al cierre de este día. Actualizar saldo conserva tus cantidades.",
    ),
    GuideStep(
      "summary",
      "Total y diferencia",
      "El total separa billetes y monedas. Faltan o Sobran compara con lo registrado; no crea un ajuste.",
    ),
    GuideStep(
      "denominations",
      "Escribe o usa los botones",
      "Introduce cuántas unidades tienes. Puedes filtrar billetes y monedas; denominaciones con el mismo valor se cuentan por separado.",
    ),
    GuideStep(
      "save",
      "Guarda sin modificar el saldo",
      "Guardar conserva el desglose y una verificación. Si no hay efectivo, indícalo con el botón correspondiente.",
    ),
    GuideStep(
      "history",
      "Consulta los conteos anteriores",
      "Aquí aparecen los últimos 25 conteos. Puedes usar uno como borrador y revisar las cantidades actuales.",
    ),
    GuideStep(
      "help",
      "Lee el procedimiento",
      "Los movimientos no actualizan automáticamente las denominaciones. Consulta los pasos o repite este recorrido.",
    ),
  ],
  "cash_denominations": [
    GuideStep(
      "title",
      "Tu catálogo de efectivo",
      "Se guarda para tu usuario; cada moneda tiene su catálogo.",
    ),
    GuideStep("currency", "USD o NIO", "Elige la moneda que vas a configurar."),
    GuideStep(
      "add",
      "Agrega o restaura",
      "Añade un billete o moneda. Restaurar iniciales archiva los personalizados y conserva el historial.",
    ),
    GuideStep(
      "catalog",
      "Edita y archiva",
      "Toca un valor para editarlo o usa sus opciones para archivar y activar. Billetes y monedas se separan; un valor editado no cambia conteos anteriores.",
    ),
    GuideStep(
      "help",
      "Revisa el alcance",
      "Los conteos guardados no se recalculan. Los borradores pueden conservar cantidades de denominaciones archivadas.",
    ),
  ],
};
