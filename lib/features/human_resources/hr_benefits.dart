typedef HrBenefitRow = Map<String, dynamic>;

double hrBenefitNumber(dynamic value) => double.tryParse('$value') ?? 0;

List<HrBenefitRow> hrBenefitDetails(HrBenefitRow payment) =>
    (payment['benefit_detail'] is List ? payment['benefit_detail'] as List : [])
        .whereType<Map>()
        .map((row) => HrBenefitRow.from(row))
        .toList();

double hrBenefitPaymentAmount(
  HrBenefitRow payment,
  String kind,
  String from,
  String through, {
  String? planId,
  bool contained = false,
}) {
  bool matches(dynamic start, dynamic end) => contained
      ? '$start'.compareTo(from) >= 0 && '$end'.compareTo(through) <= 0
      : '$start' == from && '$end' == through;
  if (payment['kind'] == kind &&
      matches(payment['period_start'], payment['period_end'])) {
    return hrBenefitNumber(payment['gross_amount']);
  }
  return hrBenefitDetails(payment)
      .where(
        (r) =>
            r['kind'] == kind &&
            (planId == null || r['plan_id'] == planId) &&
            matches(r['period_start'], r['period_end']),
      )
      .fold(0.0, (sum, r) => sum + hrBenefitNumber(r['amount']));
}

double hrBenefitPlanPaid(
  HrBenefitRow plan,
  List<HrBenefitRow> payments,
  String status,
) => payments
    .where(
      (p) =>
          p['employee_id'] == plan['employee_id'] &&
          p['currency'] == plan['currency'] &&
          p['status'] == status,
    )
    .fold(
      0.0,
      (sum, p) =>
          sum +
          hrBenefitPaymentAmount(
            p,
            '${plan['kind']}',
            '${plan['period_start']}',
            '${plan['period_end']}',
            planId: '${plan['id']}',
          ),
    );
