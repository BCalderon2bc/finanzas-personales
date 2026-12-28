const quickActionLabels = <String, String>{
  'accounts': 'Cuentas y efectivo',
  'movements': 'Movimientos',
  'budgets': 'Presupuestos',
  'debts': 'Préstamos por pagar',
  'cards': 'Tarjetas de crédito',
  'reports': 'Reportes PDF / Excel',
  'categories': 'Categorías',
  'quick': 'Registro rápido',
  'receivables': 'Préstamos por cobrar',
  'people': 'Cuentas con personas',
  'planning': 'Disponible y proyección',
  'goals': 'Metas de ahorro',
  'recurring': 'Gastos fijos y suscripciones',
  'statistics': 'Estadísticas',
  'notes': 'Notas',
  'envelopes': 'Presupuesto por sobres',
};
const defaultQuickActions = [
  'accounts',
  'movements',
  'budgets',
  'debts',
  'cards',
  'reports',
  'categories',
];
List<String> orderedQuickActions(dynamic raw) {
  final result = <String>[];
  for (final id in [
    ...(raw is List ? raw : const []),
    ...quickActionLabels.keys,
  ]) {
    if (id is String &&
        quickActionLabels.containsKey(id) &&
        !result.contains(id))
      result.add(id);
  }
  return result;
}

Set<String> hiddenQuickActions(dynamic raw) => raw is List
    ? raw.whereType<String>().where(quickActionLabels.containsKey).toSet()
    : quickActionLabels.keys.toSet().difference(defaultQuickActions.toSet());
List<String> visibleQuickActions(Map<String, dynamic> prefs) =>
    orderedQuickActions(prefs['quick_actions_order'])
        .where(
          (id) =>
              !hiddenQuickActions(prefs['quick_actions_hidden']).contains(id),
        )
        .toList();
