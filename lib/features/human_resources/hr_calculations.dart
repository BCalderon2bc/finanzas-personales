/// Calculations for estimates. Actual statutory entitlements are reviewed
/// separately; date math uses UTC dates, not local clock/DST.
typedef HrData = Map<String, dynamic>;

/// Defaults for a new manual payroll; independent of scheduling or Cron.
/// An explicit company preference overrides the previous payroll defaults.
({bool applyInss, bool applyInatec}) hrPayrollContributionDefaults({
  required bool payroll,
  HrData? automation,
}) => (
  applyInss: payroll && automation?['apply_inss'] != false,
  applyInatec: payroll && automation?['apply_inatec'] != false,
);

double hrNum(Object? x) => double.tryParse('$x') ?? 0;
DateTime hrUtc(String value) {
  final t = DateTime.parse(value);
  return DateTime.utc(t.year, t.month, t.day);
}

String hrIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime hrMin(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
DateTime hrMax(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

HrData? hrEffective(List<HrData> rows, String date) {
  final sorted =
      rows.where((r) => '${r['effective_on']}'.compareTo(date) <= 0).toList()
        ..sort((a, b) {
          final c = '${b['effective_on']}'.compareTo('${a['effective_on']}');
          if (c != 0) return c;
          final t = '${b['created_at']}'.compareTo('${a['created_at']}');
          return t != 0 ? t : '${b['id']}'.compareTo('${a['id']}');
        });
  return sorted.firstOrNull;
}

/// Inclusive dates, proportional calendar months (one full month = 1).
/// Segments by policy change; if there is no applicable policy, return null
/// instead of silently ignoring missing historical data.
double? hrAccrual({
  required String from,
  required String through,
  required List<HrData> policies,
  required String annualField,
}) {
  final start = hrUtc(from), end = hrUtc(through);
  if (end.isBefore(start)) return 0;
  double amount = 0;
  var cursor = start;
  final until = end.add(const Duration(days: 1));
  final changes = policies.map((r) => hrUtc('${r['effective_on']}')).toList()
    ..sort();
  while (cursor.isBefore(until)) {
    final current = hrEffective(policies, hrIso(cursor));
    if (current == null) return null;
    final monthStart = DateTime.utc(cursor.year, cursor.month, 1);
    final nextMonth = DateTime.utc(cursor.year, cursor.month + 1, 1);
    var next = hrMin(nextMonth, until);
    for (final change in changes) {
      if (change.isAfter(cursor) && change.isBefore(next)) {
        next = change;
        break;
      }
    }
    final fraction =
        next.difference(cursor).inDays /
        nextMonth.difference(monthStart).inDays;
    amount += hrNum(current[annualField]) / 12 * fraction;
    cursor = next;
  }
  return amount;
}

/// Article 45 reference only for a reviewed eligible indefinite contract:
/// first three years at 1 month/year, subsequent years at 20/30 month/year,
/// min 1 and max 5 salaries. No automatic offset of enterprise annuality.
double hrIndemnityReference(double salary, double years) {
  if (salary <= 0 || years < 0) return 0;
  final first = years.clamp(0, 3).toDouble();
  final after = (years - 3).clamp(0, double.infinity).toDouble();
  return salary * (first + after * 20 / 30).clamp(1, 5);
}

/// Exact progressive structure (scheduling/rounding is confirmed in SQL).
double hrAnnualTax(double annualBase, List<HrData> bands) {
  if (!annualBase.isFinite || annualBase < 0 || bands.isEmpty)
    throw const FormatException('Base o tabla IR inválida');
  double result = 0, lastFrom = 0, lastRate = 0;
  for (var i = 0; i < bands.length; i++) {
    final from = hrNum(bands[i]['from']), rate = hrNum(bands[i]['rate']);
    if (!from.isFinite ||
        !rate.isFinite ||
        from < 0 ||
        rate < 0 ||
        rate > 100 ||
        (i == 0 && from != 0) ||
        (i > 0 && (from <= lastFrom || rate < lastRate)))
      throw const FormatException('Bandas IR inválidas');
    if (i > 0)
      result +=
          (annualBase.clamp(0, from) - lastFrom).clamp(0, double.infinity) *
          lastRate /
          100;
    lastFrom = from;
    lastRate = rate;
  }
  return result +
      (annualBase - lastFrom).clamp(0, double.infinity) * lastRate / 100;
}

const hrDefaultBands = <HrData>[
  {'from': 0, 'rate': 0},
  {'from': 100000, 'rate': 15},
  {'from': 200000, 'rate': 20},
  {'from': 350000, 'rate': 25},
  {'from': 500000, 'rate': 30},
];

double hrLoanPaid(HrData loan, List<HrData> receipts, List<HrData> payments) =>
    receipts
        .where((r) => r['loan_id'] == loan['id'] && r['status'] == 'active')
        .fold<double>(0, (sum, r) => sum + hrNum(r['amount'])) +
    payments
        .where((p) => p['loan_id'] == loan['id'] && p['status'] == 'paid')
        .fold<double>(0, (sum, p) => sum + hrNum(p['loan_deduction']));
double hrLoanReserved(HrData loan, List<HrData> payments) => payments
    .where((p) => p['loan_id'] == loan['id'] && p['status'] == 'draft')
    .fold<double>(0, (sum, p) => sum + hrNum(p['loan_deduction']));
double hrLoanAvailable(
  HrData loan,
  List<HrData> receipts,
  List<HrData> payments,
) =>
    (hrNum(loan['principal']) -
            hrLoanPaid(loan, receipts, payments) -
            hrLoanReserved(loan, payments))
        .clamp(0, double.infinity)
        .toDouble();
