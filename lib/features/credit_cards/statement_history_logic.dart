/// El historial incluye vigentes, archivados y anulados, sin perder sus IDs.
List<List<Map<String, dynamic>>> filterStatementHistory(
  List<List<Map<String, dynamic>>> groups, {
  int? year,
  int? month,
}) => [
  for (final group in groups)
    if (group.any((row) {
      final day = DateTime.tryParse('${row['closing_date']}');
      return (year == null || day?.year == year) &&
          (month == null || day?.month == month);
    }))
      group,
];

const statementHistoryMonths = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];
