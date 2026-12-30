class StatementChargePeriod {
  const StatementChargePeriod(
    this.from,
    this.through, {
    required this.estimated,
  });
  final DateTime from, through;
  final bool estimated;
}

/// Cortes son fechas de calendario: no convertirlas a la zona del dispositivo.
DateTime? chargeClosingDay(dynamic raw) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:$|T)').firstMatch('$raw');
  if (match == null) return null;
  final year = int.parse(match[1]!),
      month = int.parse(match[2]!),
      day = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  return date.year == year && date.month == month && date.day == day
      ? date
      : null;
}

StatementChargePeriod? statementChargePeriod(
  Map<String, dynamic> statement,
  Iterable<Map<String, dynamic>> statements,
) {
  final closing = chargeClosingDay(statement['closing_date']);
  if (closing == null) return null;
  DateTime? previous;
  for (final row in statements) {
    if (row['credit_card_id'] != statement['credit_card_id'] ||
        row['currency'] != statement['currency'] ||
        row['is_voided'] == true)
      continue;
    final day = chargeClosingDay(row['closing_date']);
    if (day != null &&
        day.isBefore(closing) &&
        (previous == null || day.isAfter(previous)))
      previous = day;
  }
  final estimated = previous == null;
  if (previous == null) {
    final lastDay = DateTime(closing.year, closing.month, 0).day;
    previous = DateTime(
      closing.year,
      closing.month - 1,
      closing.day > lastDay ? lastDay : closing.day,
    );
  }
  return StatementChargePeriod(
    DateTime(previous.year, previous.month, previous.day + 1),
    closing,
    estimated: estimated,
  );
}
