import '../utils/money.dart';

String zeroDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String zeroDateLabel(dynamic value) {
  final d = DateTime.tryParse('$value')?.toLocal();
  return d == null
      ? 'Sin fecha'
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

DateTime zeroMonthlyDate(DateTime first, int offset) => DateTime(
  first.year,
  first.month + offset,
  first.day
      .clamp(1, DateTime(first.year, first.month + offset + 1, 0).day)
      .toInt(),
);
List<int> zeroSplit(int total, int count, {int? monthly}) {
  if (count < 1 || count > 120 || total <= 0)
    throw ArgumentError('Plan inválido.');
  final quota = monthly ?? total ~/ count, last = total - quota * (count - 1);
  if (quota <= 0 || last <= 0)
    throw ArgumentError('La cuota mensual no corresponde al monto y al plazo.');
  return List.generate(count, (i) => i == count - 1 ? last : quota);
}

class ZeroPlanData {
  const ZeroPlanData({
    required this.plans,
    required this.installments,
    required this.allocations,
    required this.transactions,
  });
  final List<Map<String, dynamic>> plans,
      installments,
      allocations,
      transactions;
  List<Map<String, dynamic>> forPlan(String id) =>
      installments
          .where((i) => i['plan_id'] == id && i['is_archived'] != true)
          .toList()
        ..sort((a, b) => (a['number'] as num).compareTo(b['number'] as num));
  Map<String, dynamic>? payment(dynamic id) =>
      transactions.where((t) => t['id'] == id).firstOrNull;
  bool live(Map<String, dynamic> a) =>
      a['is_removed'] != true &&
      payment(a['payment_id'])?['is_voided'] == false;
  int paid(Map<String, dynamic> i) => i['historical_paid'] == true
      ? moneyCents(i['amount'])
      : allocations
            .where((a) => a['installment_id'] == i['id'] && live(a))
            .fold<int>(0, (s, a) => s + moneyCents(a['amount']));
  int remaining(Map<String, dynamic> i) => (moneyCents(i['amount']) - paid(i))
      .clamp(0, moneyCents(i['amount']))
      .toInt();
  int pending(String id) =>
      forPlan(id).fold<int>(0, (s, i) => s + remaining(i));
  bool includedInCut(
    Map<String, dynamic> installment,
    Iterable<Map<String, dynamic>> statements,
  ) =>
      installment['statement_id'] != null &&
      statements.any(
        (s) => s['id'] == installment['statement_id'] && s['is_voided'] != true,
      );

  /// Una cuota incluida en un corte sigue representada allí al archivarlo.
  /// Solo anular o quitar su vínculo la devuelve a la revisión de cuotas.
  List<Map<String, dynamic>> agendaInstallments(
    Iterable<Map<String, dynamic>> statements, {
    required DateTime today,
  }) {
    final end = DateTime(today.year, today.month, today.day + 8);
    final livePlans = {
      for (final p in plans.where((p) => p['is_voided'] != true)) '${p['id']}',
    };
    final result = installments
        .where(
          (i) =>
              i['is_archived'] != true &&
              livePlans.contains('${i['plan_id']}') &&
              remaining(i) > 0 &&
              DateTime.parse('${i['due_date']}').isBefore(end) &&
              !includedInCut(i, statements),
        )
        .toList();
    result.sort((a, b) {
      final date = '${a['due_date']}'.compareTo('${b['due_date']}');
      return date != 0 ? date : '${a['id']}'.compareTo('${b['id']}');
    });
    return result;
  }

  int pendingOutsideCuts(
    String id,
    Iterable<Map<String, dynamic>> statements,
  ) => forPlan(id)
      .where((i) => !includedInCut(i, statements))
      .fold<int>(0, (sum, i) => sum + remaining(i));

  String planState(
    Map<String, dynamic> plan,
    Iterable<Map<String, dynamic>> statements,
  ) {
    if (plan['is_voided'] == true) return 'voided';
    final id = '${plan['id']}';
    if (pendingOutsideCuts(id, statements) > 0) return 'active';
    return pending(id) > 0 ? 'in_cuts' : 'paid';
  }

  int unassigned(Map<String, dynamic> p) =>
      (moneyCents(p['amount']) -
              allocations
                  .where((a) => a['payment_id'] == p['id'] && live(a))
                  .fold<int>(0, (s, a) => s + moneyCents(a['amount'])))
          .clamp(0, moneyCents(p['amount']))
          .toInt();
}
