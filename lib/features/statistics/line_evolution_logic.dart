import '../../utils/money.dart';

class EvolutionPoint {
  const EvolutionPoint(this.start, this.end, this.units, this.count);
  final DateTime start, end;
  final int units, count;
}

List<EvolutionPoint> evolutionPoints(
  List<Map<String, dynamic>> days,
  DateTime start,
  DateTime end,
  String grouping,
  bool cumulative,
) {
  final first = DateTime.utc(start.year, start.month, start.day);
  final last = DateTime.utc(end.year, end.month, end.day);
  if (last.isBefore(first) || last.difference(first).inDays >= 366) {
    throw StateError('Elige un período de hasta 366 días.');
  }
  final values = {for (final row in days) '${row['day']}': row};
  final result = <EvolutionPoint>[];
  var current = first, running = BigInt.zero, runningCount = 0;
  while (!current.isAfter(last)) {
    final DateTime next;
    if (grouping == 'month') {
      next = DateTime.utc(current.year, current.month + 1);
    } else {
      next = current.add(Duration(days: grouping == 'week' ? 7 : 1));
    }
    var limit = next.subtract(const Duration(days: 1));
    if (limit.isAfter(last)) limit = last;
    var units = BigInt.zero, count = 0;
    for (
      var d = current;
      !d.isAfter(limit);
      d = d.add(const Duration(days: 1))
    ) {
      final row =
          values['${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'];
      if (row != null) {
        units += BigInt.from(moneyCents(row['amount']));
        count += (row['count'] as num).toInt();
      }
    }
    running += units;
    runningCount += count;
    final displayed = cumulative ? running : units;
    if (displayed.abs() > BigInt.from(maxExactMoneyUnits))
      throw StateError(
        'El total supera el rango de precisión admitido. Reduce el período.',
      );
    result.add(
      EvolutionPoint(
        DateTime(current.year, current.month, current.day),
        DateTime(limit.year, limit.month, limit.day),
        displayed.toInt(),
        cumulative ? runningCount : count,
      ),
    );
    current = limit.add(const Duration(days: 1));
  }
  return result;
}

String evolutionDay(DateTime d) => '${d.day}/${d.month}';
String evolutionIso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String evolutionLongDay(DateTime d) => '${d.day}/${d.month}/${d.year}';
