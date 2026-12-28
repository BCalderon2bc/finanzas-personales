const cardToolTitles = <String, String>{
  'unassigned': 'Pagos sin aplicar al corte',
  'cycles': 'Compras y fechas de corte',
  'ending': 'Cuotas que están por terminar',
  'recurring': 'Cargos recurrentes',
  'receipts': 'Comprobantes por completar',
  'history': 'Historial de límite y condiciones',
};
const cardToolDescriptions = <String, String>{
  'unassigned':
      'Son pagos ya registrados, no nuevos pagos por hacer. Vincular uno al corte no vuelve a descontarlo de tu cuenta. Si tiene cuotas aplicadas, revisa que pertenezcan al mismo corte.',
  'cycles':
      'Distingue compra, contabilización y corte confirmado. Las fechas calculadas son una referencia: el banco puede contabilizar después del corte. Puedes corregir estos metadatos sin modificar el importe.',
  'ending':
      'Planes con hasta tres cuotas pendientes según sus asignaciones. El compromiso mensual solo se libera al completar los pagos. Esto no aumenta ahora el disponible de la tarjeta. Si están en un corte, concilia sus pagos allí y en el plan.',
  'recurring':
      'Busca hasta 12 meses de compras en esta tarjeta. Mismo concepto y moneda, con dos cobros separados entre 20 y 45 días, es solo un candidato. Confirma el concepto al organizarlo; un cobro repetido no prueba un error.',
  'receipts':
      'Compras sin archivos adjuntos. Añade o revisa sus comprobantes directamente. La lista consulta 25 movimientos por página; no descarga los archivos hasta abrirlos.',
  'history':
      'Guarda automáticamente cambios de límite, tasas, membresía, días de corte/pago y tasa del límite desde la instalación de esta función. La primera instantánea no reconstruye condiciones anteriores ni aplica tasas retroactivas.',
};
const conditionLabels = <String, String>{
  'currency': 'Moneda del límite',
  'credit_limit': 'Límite',
  'annual_interest_rate': 'Tasa anual base',
  'annual_interest_rate_nio': 'Tasa anual NIO',
  'annual_interest_rate_usd': 'Tasa anual USD',
  'annual_fee': 'Membresía anual configurada',
  'closing_day': 'Día de corte',
  'payment_day': 'Día de pago',
  'minimum_payment_rate': 'Porcentaje mínimo',
  'limit_exchange_rate': 'Tasa del límite',
};
List<String> changedConditionKeys(
  Map<String, dynamic>? before,
  Map<String, dynamic> after,
) => [
  for (final key in conditionLabels.keys)
    if (before == null || before[key] != after[key]) key,
];
DateTime? cardToolDate(dynamic value) {
  if (value == null) return null;
  final parsed = DateTime.tryParse('$value');
  if (parsed == null) return null;
  final local = parsed.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime? estimatedClosingDate(DateTime day, dynamic closingDay) {
  final n = num.tryParse('$closingDay')?.toInt();
  if (n == null || n < 1 || n > 31) return null;
  DateTime closing(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, n > last ? last : n);
  }

  final current = closing(day.year, day.month);
  return day.isAfter(current) ? closing(day.year, day.month + 1) : current;
}

({DateTime? date, bool confirmed, bool historical, bool voided, bool nearCut})
cardCycleInfo(Map<String, dynamic> row, dynamic currentClosing) {
  if (row['cut_voided'] == true)
    return (
      date: null,
      confirmed: false,
      historical: false,
      voided: true,
      nearCut: false,
    );
  final confirmed = cardToolDate(row['confirmed_cut']);
  if (row['billed_statement_id'] != null && confirmed != null)
    return (
      date: confirmed,
      confirmed: true,
      historical: true,
      voided: false,
      nearCut: false,
    );
  final day = cardToolDate(row['posted_on']) ?? cardToolDate(row['date']);
  final conditions = row['conditions'] is Map
      ? Map<String, dynamic>.from(row['conditions'] as Map)
      : null;
  final historical = conditions != null;
  if (day == null)
    return (
      date: null,
      confirmed: false,
      historical: historical,
      voided: false,
      nearCut: false,
    );
  final closing = conditions?['closing_day'] ?? currentClosing;
  final date = estimatedClosingDate(day, closing);
  final previous = estimatedClosingDate(
    DateTime(day.year, day.month, 1).subtract(const Duration(days: 1)),
    closing,
  );
  final near =
      date != null && date.difference(day).inDays.abs() <= 2 ||
      previous != null && day.difference(previous).inDays.abs() <= 2;
  return (
    date: date,
    confirmed: false,
    historical: historical,
    voided: false,
    nearCut: near,
  );
}
