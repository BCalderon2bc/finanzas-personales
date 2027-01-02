import 'hr_benefits.dart';
import 'hr_calculations.dart';

/// Un componente del bruto de un comprobante. Las deducciones se mantienen
/// en el comprobante completo, no se distribuyen entre conceptos.
class HrHistoryComponent {
  const HrHistoryComponent({
    required this.kind,
    required this.amount,
    required this.from,
    required this.through,
    this.included = false,
  });
  final String kind, from, through;
  final double amount;
  final bool included;
}

class HrHistoryPayment {
  const HrHistoryPayment(this.payment, this.date, this.components);
  final HrData payment;
  final String date;
  final List<HrHistoryComponent> components;
  String get currency => (payment['currency'] ?? '').toString();
  String get status => (payment['status'] ?? '').toString();
  double get matchingGross => components.fold(0.0, (s, c) => s + c.amount);
  double get net => hrNum(payment['net_amount']);
}

String hrHistoryDate(HrData p, {bool byPeriod = false}) {
  final paid = (p['paid_on'] ?? '').toString();
  return !byPeriod && paid.isNotEmpty
      ? paid
      : (p['period_end'] ?? '').toString();
}

List<HrHistoryComponent> hrHistoryComponents(HrData payment) {
  final details = hrBenefitDetails(payment);
  final included = details.fold(0.0, (s, r) => s + hrNum(r['amount']));
  return [
    HrHistoryComponent(
      kind: (payment['kind'] ?? '').toString(),
      // V4 guarda las cuotas dentro del bruto y neto del comprobante.
      amount: hrNum(payment['gross_amount']) - included,
      from: (payment['period_start'] ?? '').toString(),
      through: (payment['period_end'] ?? '').toString(),
    ),
    for (final detail in details)
      HrHistoryComponent(
        kind: (detail['kind'] ?? '').toString(),
        amount: hrNum(detail['amount']),
        from: (detail['period_start'] ?? '').toString(),
        through: (detail['period_end'] ?? '').toString(),
        included: true,
      ),
  ];
}

/// Cada comprobante aparece una sola vez, aun cuando contiene dos o más
/// conceptos. Fecha de desembolso para los pagados y cierre para borradores.
List<HrHistoryPayment> hrPaymentHistory(
  List<HrData> payments, {
  String? from,
  String? through,
  String kind = 'all',
  String status = 'all',
  bool byPeriod = false,
}) {
  final result = <HrHistoryPayment>[];
  final seen = <String>{};
  for (final p in payments) {
    if (status != 'all' && p['status'] != status) continue;
    final date = hrHistoryDate(p, byPeriod: byPeriod);
    if (from != null && date.compareTo(from) < 0) continue;
    if (through != null && date.compareTo(through) > 0) continue;
    final components = hrHistoryComponents(
      p,
    ).where((c) => kind == 'all' || c.kind == kind).toList();
    if (components.isEmpty) continue;
    final id = (p['id'] ?? '').toString();
    if (id.isNotEmpty && !seen.add(id)) continue;
    result.add(HrHistoryPayment(p, date, components));
  }
  result.sort((a, b) {
    final date = b.date.compareTo(a.date);
    return date != 0
        ? date
        : (b.payment['id'] ?? '').toString().compareTo(
            (a.payment['id'] ?? '').toString(),
          );
  });
  return result;
}

/// Monedas y estados siempre separados. El neto nunca se suma por componente.
/// Con filtro de concepto, el importe es el bruto del componente seleccionado.
Map<String, Map<String, double>> hrHistoryTotals(
  List<HrHistoryPayment> groups, {
  required bool allConcepts,
}) {
  final result = <String, Map<String, double>>{};
  for (final group in groups) {
    final totals = result.putIfAbsent(group.currency, () => {});
    totals[group.status] =
        (totals[group.status] ?? 0) +
        (allConcepts ? group.net : group.matchingGross);
  }
  return result;
}

/// Bruto por moneda, concepto y estado. La nómina se presenta sin las cuotas
/// incluidas, que aparecen en sus propios conceptos.
Map<String, Map<String, Map<String, double>>> hrHistoryConceptTotals(
  List<HrHistoryPayment> groups,
) {
  final result = <String, Map<String, Map<String, double>>>{};
  for (final group in groups) {
    final currency = result.putIfAbsent(group.currency, () => {});
    for (final component in group.components) {
      final concept = currency.putIfAbsent(component.kind, () => {});
      concept[group.status] = (concept[group.status] ?? 0) + component.amount;
    }
  }
  return result;
}
