import '../lib/utils/money.dart';
import '../lib/data/exchange_rate.dart';
import '../lib/data/person_account_export_report.dart';
import '../lib/data/receivable_loan_logic.dart';
import '../lib/features/dashboard/dashboard_visual_data.dart';
import '../lib/features/dashboard/dashboard_period.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
  print('PASS $message');
}

void main() {
  for (final pair in <(String, String)>[
    ('0', '0.00'),
    ('0.000001', '0.01'),
    ('1.000001', '1.01'),
    ('1.001', '1.01'),
    ('1.004', '1.01'),
    ('1.005', '1.01'),
    ('1.01', '1.01'),
    ('584.885', '584.89'),
    ('67.045923', '67.05'),
    ('106.660001', '106.67'),
    ('-0.000001', '-0.01'),
    ('-1.001', '-1.01'),
    ('-1.01', '-1.01'),
    ('1000.000001', '1,000.01'),
  ]) {
    final value = moneyCents(pair.$1);
    check(formatAmountCents(value) == pair.$2, 'Upward display ${pair.$1}');
    check(
      formatRecordAmountCents(value) == pair.$2,
      'Same record display ${pair.$1}',
    );
    check(
      totalUnitsRounded(totalUnitsRounded(value)) == totalUnitsRounded(value),
      'Idempotent rounding ${pair.$1}',
    );
  }
  check(
    moneyCents('584.885') == 584885000,
    'Stored precision remains six decimals',
  );
  final r = ExchangeRate.tryParse('36.6243')!;
  final before = moneyCents('2455.51');
  final payment = moneyCents('67.05');
  final converted = r.convert(payment, 'USD', 'NIO');
  check(converted == 2455659315, 'Exact conversion from screenshot');
  check(
    converted - before == 149315 &&
        formatMoneyCents(converted - before, 'NIO') == 'C\$0.15',
    'Screenshot residual is a real overpayment, not a lost cent',
  );
  final report = PersonAccountExportReport(
    title: 'Test',
    period: 'Test',
    generatedAt: DateTime(2026),
    tables: [],
    totals: [],
    notes: [],
    ownerName: 'Owner',
    personName: 'Person',
    closingCents: -before,
    settlementRate: r,
  );
  check(
    report.paymentUsdCents == payment && report.paymentUsdExcessNio == 149315,
    'Payment quote and excess use the same exchange rate',
  );
  check(
    report.paymentRoundingNote.contains('C\$0.15'),
    'Export explains payer credit',
  );
  final boundary = ExchangeRate.tryParse('2')!;
  check(
    boundary.paymentAmountUp(moneyCents('2.000001'), 'NIO', 'USD') ==
        moneyCents('1.01'),
    'Payable quote has no intermediate six-decimal rounding',
  );
  final loans = <Map<String, dynamic>>[
    {
      'id': 'loan',
      'borrower_name': 'Ana',
      'principal_amount': 1000,
      'currency': 'USD',
      'account_id': 'cash',
      'loan_date': '2026-12-01',
    },
  ];
  final payments = <Map<String, dynamic>>[
    {
      'id': 'p',
      'loan_id': 'loan',
      'account_id': 'cash',
      'principal_amount': 20,
      'interest_amount': 3,
      'account_amount': 23,
      'currency': 'USD',
      'payment_date': '2026-12-10',
    },
    {
      'id': 'cross',
      'loan_id': 'loan',
      'account_id': 'nio',
      'principal_amount': 100,
      'interest_amount': 10,
      'applied_principal_amount': 2.5,
      'account_amount': 110,
      'currency': 'NIO',
      'exchange_rate': 40,
      'payment_date': '2026-12-11',
    },
    {
      'id': 'void',
      'loan_id': 'loan',
      'account_id': 'cash',
      'principal_amount': 99,
      'interest_amount': 0,
      'currency': 'USD',
      'payment_date': '2026-12-12',
      'is_voided': true,
    },
  ];
  final raw = receivableAccountMovements(loans, payments);
  final rows = weeklyAccountRows(raw, [], []);
  final period = DashboardPeriod(DateTime(2026, 12, 8), DateTime(2026, 12, 14));
  final usd = weeklyAccountTotals(period, rows, 'USD');
  final nio = weeklyAccountTotals(period, rows, 'NIO');
  check(
    usd.fold<int>(0, (s, b) => s + b.income) == moneyCents('23'),
    'Collected principal and interest appear once',
  );
  check(
    nio.fold<int>(0, (s, b) => s + b.income) == moneyCents('110'),
    'Cross currency collection uses bank total without converting twice',
  );
  final detail = weeklyBarMovements(period, rows, 'USD', 'income');
  check(
    detail.fold<int>(0, (s, row) => s + moneyCents(row['amount'])) ==
        moneyCents('23'),
    'Weekly chart and clicked detail agree',
  );
  check(
    raw.any((r) => r['transaction_type'] == 'deposit'),
    'Chart projection preserves original accounting type',
  );
  check(
    !rows.any((r) => '${r['id']}'.contains('void')),
    'Voided collection excluded',
  );
  check(
    formatAmountCents(moneyCents('0.004') + moneyCents('0.004')) == '0.01',
    'Totals round once after adding exact values',
  );
  print('ALL ROUNDING AND COLLECTION TESTS PASSED');
}
