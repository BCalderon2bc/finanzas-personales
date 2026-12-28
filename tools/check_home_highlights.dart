import '../lib/features/statistics/briefs/home_highlight_logic.dart';
import '../lib/data/card_statement_logic.dart';
import '../lib/data/productivity_logic.dart';

int checks = 0;
void check(bool ok, String label) {
  if (!ok) throw StateError(label);
  checks++;
  print('PASS $label');
}

void main() {
  final today = DateTime(2026, 12, 26);
  Map<String, dynamic> cut(
    String id,
    String due, {
    String balance = '100',
    bool archived = false,
  }) => {
    'id': id,
    'credit_card_id': 'card',
    'currency': 'USD',
    'due_date': due,
    'balance_due': balance,
    'minimum_due': '10',
    'is_archived': archived,
  };
  final statements = [
    cut('later', '2027-01-05'),
    cut('soon', '2026-12-27'),
    cut('overdue', '2026-12-25'),
    cut('covered', '2026-12-24', balance: '0'),
    cut('archived', '2026-11-01', archived: true),
    cut('unknown', '2026-12-29'),
  ];
  final data = CardStatementData(
    statements: statements,
    links: [
      {'statement_id': 'unknown', 'payment_id': 'missing'},
    ],
    payments: [],
  );
  final ranked = prioritizedStatements(data, today);
  check(
    ranked.map((r) => r.statement['id']).join(',') ==
        'overdue,unknown,soon,later',
    'Overdue minimum first, unresolved links next, then closest dates',
  );
  check(
    ranked.every(
      (r) => r.statement['id'] != 'covered' && r.statement['id'] != 'archived',
    ),
    'Covered or archived cuts cannot demand another payment',
  );
  check(
    ranked[1].remaining == null,
    'Unknown payment link never becomes a false unpaid total',
  );
  final creditData = CardStatementData(
    statements: [cut('credit', '2026-12-25')],
    links: [
      {'statement_id': 'credit', 'payment_id': 'pay'},
    ],
    payments: [
      {
        'id': 'pay',
        'credit_card_id': 'card',
        'currency': 'USD',
        'transaction_type': 'payment',
        'amount': '70',
      },
      {
        'id': 'refund',
        'credit_card_id': 'card',
        'currency': 'USD',
        'transaction_type': 'refund',
        'amount': '20',
      },
    ],
    credits: [
      {
        'statement_id': 'credit',
        'refund_id': 'refund',
        'balance_credit': '20',
        'minimum_credit': '0',
      },
    ],
  );
  final progress = prioritizedStatements(creditData, today).single;
  check(
    progress.remaining == 10000000 && progress.minimumRemaining == 0,
    'Payment plus credit leaves ten dollars, without adding the minimum twice',
  );
  final saved = ['metrics', 'upcoming', 'brief_review'];
  final ordered = orderedHome(saved);
  check(
    ordered.sublist(ordered.length - 5).join(',') ==
        homeHighlightTitles.keys.map((k) => 'highlight_$k').join(','),
    'All five new summaries append to saved home order',
  );
  check(
    saved.join(',') == 'metrics,upcoming,brief_review',
    'Adding new sections preserves saved preference input',
  );
  check(
    hiddenHome({
      'dashboard_hidden': ['highlight_attention'],
    }).contains('highlight_attention'),
    'New attention summary can be hidden',
  );
  check(
    orderedHome(['highlight_fixed', 'metrics']).first == 'highlight_fixed',
    'User can move a new summary to the top',
  );
  print('OK $checks home checks');
}
