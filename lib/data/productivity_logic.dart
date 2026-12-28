const homeSections = <String, String>{
  'quick_actions': 'Accesos rápidos',
  'metrics': 'Resumen general',
  'financial_status': 'Así van tus finanzas',
  'health': 'Gráficas de categorías y gasto por tarjeta',
  'panels': 'Categorías, actividad y cuentas por cobrar',
  'extras': 'Resúmenes adicionales',
  'weekly': 'Ingresos y gastos por semana',
  'payments': 'Pagos de deudas y cuotas',
  'cards': 'Comparación de tarjetas',
  'upcoming': 'Próximos pagos',
  'insight_comparison': 'Este mes frente al anterior',
  'insight_wealth': 'Evolución de tu patrimonio',
  'insight_calendar': 'Calendario del dinero',
  'brief_until_income': 'Hasta tu próximo ingreso',
  'brief_changes': 'Qué cambió desde el mes pasado',
  'brief_review': 'Pendientes por revisar',
  'highlight_priority': '¿Qué tarjeta debo pagar primero?',
  'highlight_purchases': 'Mis gastos más grandes',
  'highlight_incoming': 'Cuánto dinero está por entrar',
  'highlight_fixed': 'Mis gastos fijos están cambiando',
  'highlight_attention': 'Lo que necesita atención',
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
  final previous = saved is List ? saved.map((e) => '$e').toList() : <String>[];
  if (!previous.contains('quick_actions')) previous.insert(0, 'quick_actions');
  // La antigua sección health incluía el resumen: conservar su ubicación al separarlo.
  if (!previous.contains('financial_status') && previous.contains('health')) {
    previous.insert(previous.indexOf('health'), 'financial_status');
  }
  for (final id in [...previous, ...homeSections.keys]) {
    if (homeSections.containsKey(id) && !result.contains(id)) result.add(id);
  }
  return result;
}

Set<String> hiddenHome(Map<String, dynamic> prefs) {
  final hidden = {for (final id in prefs['dashboard_hidden'] ?? []) '$id'};
  final saved = prefs['dashboard_order'];
  if (hidden.contains('health') &&
      (saved is! List || !saved.contains('financial_status'))) {
    hidden.add('financial_status');
  }
  return hidden.intersection(homeSections.keys.toSet());
}
