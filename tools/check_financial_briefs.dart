import '../lib/features/statistics/briefs/brief_logic.dart';
import '../lib/features/planning/planning_logic.dart';
import '../lib/data/productivity_logic.dart';
import '../lib/utils/money.dart';

int n = 0;
void check(bool v, String label) {
  if (!v) throw StateError(label);
  n++;
  print('PASS $label');
}

void main() {
  final groups = <Map<String, dynamic>>[
    {'kind': 'income', 'amount': '500'},
    {'kind': 'expense', 'amount': '100'},
    {'kind': 'card_payment', 'amount': '-20'},
    {'kind': 'debt_payment', 'amount': '-60'},
    {'kind': 'deposit', 'amount': '30'},
    {'kind': 'transfer', 'amount': '-10'},
    {'kind': 'transfer_in', 'amount': '10'},
  ];
  groups[1]['amount'] = '-100';
  final c = cashUseTotals(groups);
  check(
    c.incoming == moneyCents('530'),
    'Cash received includes deposits separately from earned income',
  );
  check(
    c.outgoing == moneyCents('180'),
    'Cash spending includes one card payment and one debt payment',
  );
  check(
    c.variation == moneyCents('350'),
    'Internal same-currency transfers do not change combined cash',
  );
  final snapshot = <String, dynamic>{
    'today': '2026-12-26',
    'accounts': [
      {
        'id': 'a',
        'currency': 'USD',
        'balance': '1000',
        'is_active': true,
        'account_type': 'cash',
      },
    ],
    'goals': [
      {
        'account_id': 'a',
        'currency': 'USD',
        'archived': false,
        'saved_amount': '100',
      },
    ],
    'events': [
      {
        'key': '1',
        'due_date': '2027-01-31',
        'currency': 'USD',
        'direction': 'expense',
        'kind': 'installment',
        'amount': '200',
        'account_id': null,
      },
      {
        'key': '2',
        'due_date': '2027-01-15',
        'currency': 'USD',
        'direction': 'expense',
        'kind': 'service',
        'amount': '50',
        'account_id': null,
      },
      {
        'key': '3',
        'due_date': '2027-01-15',
        'currency': 'USD',
        'direction': 'income',
        'kind': 'manual',
        'amount': '500',
        'account_id': 'a',
      },
      {
        'key': '4',
        'due_date': '2027-01-15',
        'currency': 'USD',
        'direction': 'expense',
        'kind': 'service',
        'amount': null,
        'account_id': null,
      },
      {
        'key': '5',
        'due_date': '2027-02-01',
        'currency': 'USD',
        'direction': 'expense',
        'kind': 'manual',
        'amount': '999',
        'account_id': 'a',
      },
      {
        'key': '6',
        'due_date': '2026-12-31',
        'currency': 'USD',
        'direction': 'expense',
        'kind': 'manual',
        'amount': '888',
        'account_id': 'a',
      },
      {
        'key': '7',
        'due_date': '2027-01-15',
        'currency': 'NIO',
        'direction': 'expense',
        'kind': 'manual',
        'amount': '2000',
        'account_id': null,
      },
    ],
  };
  final p = nextMonthLoad(snapshot, 'USD', selected: {'a'});
  check(
    p.registered == moneyCents('200'),
    'Next month includes final day across year boundary',
  );
  check(p.estimated == 0, 'Automatic services excluded from cash planning');
  check(
    p.income == moneyCents('500'),
    'Planned income is separately identified',
  );
  check(
    p.unknown == 0,
    'Excluded variable services do not inflate unknown commitments',
  );
  check(
    p.events.length == 2,
    'Current month, following month and other currency excluded',
  );
  final deselected = nextMonthLoad(snapshot, 'USD', selected: {});
  check(
    deselected.income == 0 && deselected.registered == moneyCents('200'),
    'Account selection keeps unassigned obligations',
  );
  final cash = projectCash(snapshot, {'a'}, 'USD');
  check(
    cash.reserved == moneyCents('100'),
    'Goal reserve uses existing projection rule',
  );
  check(
    cash.cutoff == DateTime(2027, 1, 15) && !cash.noIncome,
    'Next income cutoff reused',
  );
  final noIncome = Map<String, dynamic>.from(snapshot);
  noIncome['events'] = (snapshot['events'] as List)
      .where((e) => e['direction'] != 'income')
      .toList();
  check(
    projectCash(noIncome, {'a'}, 'USD').noIncome,
    'Missing next income remains explicit, not invented',
  );
  final old = ['weekly', 'insight_calendar', 'metrics'];
  final order = orderedHome(old);
  check(
    order.take(3).join(',') == old.join(','),
    'Existing user order retained',
  );
  check(
    order.where((id) => id.startsWith('brief_')).join(',') ==
        'brief_until_income,brief_changes,brief_review',
    'Prior home briefs retain their relative order',
  );
  check(
    hiddenHome({
      'dashboard_hidden': ['brief_review'],
    }).contains('brief_review'),
    'Home briefs can be hidden',
  );
  check(briefTitles.length == 8, 'All eight requested brief types have labels');
  print('ALL $n FINANCIAL BRIEF LOGIC CHECKS PASSED');
}
