import '../lib/data/card_statement_logic.dart';
import '../lib/data/zero_plan_logic.dart';

void check(bool condition, String label) {
  if (!condition) throw StateError(label);
}

void main() {
  final statement = <String, dynamic>{
    'id': 's',
    'credit_card_id': 'c',
    'currency': 'USD',
    'balance_due': 100,
    'minimum_due': 20,
  };
  final links = <Map<String, dynamic>>[
    {'statement_id': 's', 'payment_id': 'p'},
    {'statement_id': 's', 'payment_id': 'void'},
  ];
  final rows = <Map<String, dynamic>>[
    {
      'id': 'p',
      'credit_card_id': 'c',
      'currency': 'USD',
      'transaction_type': 'payment',
      'amount': 30,
      'is_voided': false,
    },
    {
      'id': 'void',
      'credit_card_id': 'c',
      'currency': 'USD',
      'transaction_type': 'payment',
      'amount': 40,
      'is_voided': true,
    },
    {
      'id': 'r',
      'credit_card_id': 'c',
      'currency': 'USD',
      'transaction_type': 'refund',
      'amount': 10,
      'is_voided': false,
    },
    for (var i = 0; i < 10000; i++)
      {
        'id': 'purchase$i',
        'credit_card_id': 'c',
        'currency': 'USD',
        'transaction_type': 'purchase',
        'amount': 5,
        'is_voided': false,
      },
  ];
  final credits = <Map<String, dynamic>>[
    {
      'statement_id': 's',
      'refund_id': 'r',
      'balance_credit': 10,
      'minimum_credit': 5,
      'is_removed': false,
    },
  ];
  final filtered = rows
      .where((r) => ['payment', 'refund'].contains(r['transaction_type']))
      .toList();
  final original = calculateStatementProgress(statement, links, rows, credits);
  final optimized = calculateStatementProgress(
    statement,
    links,
    filtered,
    credits,
  );
  check(original.known == optimized.known, 'Same known state');
  check(original.remaining == optimized.remaining, 'Same remaining');
  check(
    original.minimumRemaining == optimized.minimumRemaining,
    'Same minimum',
  );
  check(original.paid == optimized.paid, 'Same paid amount');
  check(original.balanceCredit == optimized.balanceCredit, 'Same credit');
  check(filtered.length == 3, '10,000 unrelated purchases excluded');
  final installment = <String, dynamic>{
    'id': 'i',
    'plan_id': 'plan',
    'amount': 50,
    'historical_paid': false,
  };
  final allocations = <Map<String, dynamic>>[
    {
      'installment_id': 'i',
      'payment_id': 'p',
      'amount': 20,
      'is_removed': false,
    },
    {
      'installment_id': 'i',
      'payment_id': 'void',
      'amount': 20,
      'is_removed': false,
    },
  ];
  final full = ZeroPlanData(
    plans: [],
    installments: [installment],
    allocations: allocations,
    transactions: rows,
  );
  final light = ZeroPlanData(
    plans: [],
    installments: [installment],
    allocations: allocations,
    transactions: rows
        .where((r) => r['transaction_type'] == 'payment')
        .toList(),
  );
  check(
    full.remaining(installment) == light.remaining(installment),
    'Same agenda remaining',
  );
  check(full.paid(installment) == light.paid(installment), 'Same agenda paid');
  print('8 performance invariants passed.');
}
