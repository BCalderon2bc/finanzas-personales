import '../../utils/money.dart';

int planningSum(int a, int b) {
  final result = BigInt.from(a) + BigInt.from(b);
  if (result.abs() > BigInt.from(maxExactMoneyUnits)) {
    throw StateError(
      'El total supera el rango de precisión. Selecciona menos cuentas para revisarlas por separado.',
    );
  }
  return result.toInt();
}

DateTime planDay(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime planDate(dynamic value) => planDay(DateTime.parse('$value'));
String planDateText(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String planIso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int goalMonthlyUnits(Map<String, dynamic> goal, DateTime today) {
  final remaining =
      moneyCents(goal['target_amount']) - moneyCents(goal['saved_amount']);
  if (remaining <= 0) return 0;
  final due = planDate(goal['deadline']);
  final months = ((due.year - today.year) * 12 + due.month - today.month + 1)
      .clamp(1, 12000);
  final amount =
      (BigInt.from(remaining) + BigInt.from(months - 1)) ~/ BigInt.from(months);
  return totalUnitsRounded(amount.toInt());
}

class CashProjection {
  const CashProjection(
    this.balance,
    this.reserved,
    this.commitments,
    this.available,
    this.cutoff,
    this.noIncome,
    this.unknown,
    this.events,
    this.daily,
  );
  final int balance, reserved, commitments, available, unknown;
  final DateTime cutoff;
  final bool noIncome;
  final List<Map<String, dynamic>> events;
  final List<int> daily;
}

CashProjection projectCash(
  Map<String, dynamic> snapshot,
  Set<String> selected,
  String currency,
) {
  final today = planDate(snapshot['today']);
  final end = DateTime(today.year, today.month, today.day + 30);
  final accounts = (snapshot['accounts'] as List).cast<Map>();
  var balance = 0, reserved = 0;
  for (final a in accounts) {
    if (selected.contains('${a['id']}') && a['currency'] == currency)
      balance = planningSum(balance, moneyCents(a['balance']));
  }
  for (final g in snapshot['goals'] as List) {
    if (g['archived'] != true &&
        g['currency'] == currency &&
        selected.contains('${g['account_id']}')) {
      reserved = planningSum(reserved, moneyCents(g['saved_amount']));
    }
  }
  final events = <Map<String, dynamic>>[];
  for (final value in snapshot['events'] as List) {
    final e = Map<String, dynamic>.from(value as Map);
    if (e['kind'] == 'service') continue;
    if (e['currency'] != currency ||
        (e['account_id'] != null && !selected.contains('${e['account_id']}')))
      continue;
    final day = planDate(e['due_date']);
    if (e['direction'] == 'income' && day.isBefore(today)) continue;
    events.add(e);
  }
  events.sort(
    (a, b) => '${a['due_date']}:${a['key']}'.compareTo(
      '${b['due_date']}:${b['key']}',
    ),
  );
  final incomes = events
      .where((e) => e['direction'] == 'income' && e['amount'] != null)
      .toList();
  final cutoff = incomes.isEmpty ? end : planDate(incomes.first['due_date']);
  final visibleUntil = cutoff.isAfter(end) ? cutoff : end;
  events.removeWhere((e) => planDate(e['due_date']).isAfter(visibleUntil));
  var commitments = 0, unknown = 0;
  final changes = List<int>.filled(31, 0);
  for (final e in events) {
    final day = planDate(e['due_date']);
    if (e['amount'] == null) {
      unknown++;
      continue;
    }
    final units = moneyCents(e['amount']);
    if (e['direction'] == 'expense' && !day.isAfter(cutoff))
      commitments = planningSum(commitments, units);
    if (day.isAfter(end)) continue;
    // Diferencia de fechas civiles; evita errores por cambios de horario de verano.
    final offset = DateTime.utc(day.year, day.month, day.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays
        .clamp(0, 30);
    changes[offset] = planningSum(
      changes[offset],
      e['direction'] == 'income' ? units : -units,
    );
  }
  var running = balance;
  final daily = <int>[];
  for (final change in changes) {
    running = planningSum(running, change);
    planningSum(running, -reserved);
    daily.add(running);
  }
  return CashProjection(
    balance,
    reserved,
    commitments,
    planningSum(planningSum(balance, -reserved), -commitments),
    cutoff,
    incomes.isEmpty,
    unknown,
    events,
    daily,
  );
}
