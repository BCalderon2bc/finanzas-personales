const homeSections = <String, String>{
  'metrics': 'Resumen general',
  'health': 'Salud financiera y gasto por tarjeta',
  'panels': 'Categorías, actividad y cuentas por cobrar',
  'extras': 'Resúmenes adicionales',
  'weekly': 'Ingresos y gastos por semana',
  'payments': 'Pagos de deudas y cuotas',
  'cards': 'Comparación de tarjetas',
  'upcoming': 'Próximos pagos',
};
const reminderKinds = <String, String>{
  'card_cut': 'Cortes de tarjetas',
  'card_due': 'Pagos de tarjetas',
  'installment': 'Cuotas de préstamos',
  'debt': 'Vencimiento de deudas',
  'receivable': 'Cobros pendientes',
  'service': 'Servicios mensuales',
};
List<String> orderedHome(dynamic saved) {
  final result = <String>[];
  for (final id in [
    if (saved is List) ...saved.map((e) => '$e'),
    ...homeSections.keys,
  ]) {
    if (homeSections.containsKey(id) && !result.contains(id)) result.add(id);
  }
  return result;
}
