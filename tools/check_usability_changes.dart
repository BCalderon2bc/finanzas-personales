import '../lib/data/category_form_logic.dart';
import '../lib/features/planning/planning_logic.dart';
import '../lib/features/statistics/briefs/brief_logic.dart';
import '../lib/features/dashboard/menu_structure.dart';
import '../lib/utils/money.dart';

int checks = 0;
void check(bool ok, String label) {
  if (!ok) throw StateError(label);
  checks++;
  print('PASS $label');
}

void main() {
  final categories = <Map<String, dynamic>>[
    {
      'id': 'a',
      'name': 'Comida',
      'category_type': 'expense',
      'is_active': true,
    },
    {'id': 'b', 'name': 'Luz', 'category_type': 'expense', 'is_active': false},
  ];
  check(
    categoryNameError('   ', 'expense', categories) != null,
    'Empty category name rejected',
  );
  check(
    categoryNameError('comida', 'expense', categories) != null,
    'Duplicate same type detected ignoring case',
  );
  check(
    categoryNameError(' Comida ', 'expense', categories, editingId: 'a') ==
        null,
    'Editing category does not conflict with itself',
  );
  check(
    categoryNameError('Luz', 'expense', categories) != null,
    'Inactive category remains protected from accidental duplication',
  );
  check(
    categoryNameError('Comida', 'income', categories) == null,
    'Different category types may reuse a name',
  );
  check(
    categoryNameError('Nueva', 'expense', categories) == null,
    'New valid category can be saved',
  );
  check(
    categoryNameError('x' * 101, 'expense', categories) != null,
    'Excessive category name rejected',
  );
  final snapshot = <String, dynamic>{
    'today': '2026-12-27',
    'accounts': [
      {'id': 'cash', 'currency': 'USD', 'balance': '1000'},
    ],
    'goals': [],
    'events': [
      {
        'key': 'service1',
        'kind': 'service',
        'currency': 'USD',
        'direction': 'expense',
        'due_date': '2026-12-28',
        'amount': '100',
        'account_id': null,
      },
      {
        'key': 'service2',
        'kind': 'service',
        'currency': 'USD',
        'direction': 'expense',
        'due_date': '2026-12-28',
        'amount': null,
        'account_id': null,
      },
      {
        'key': 'manual1',
        'kind': 'manual',
        'currency': 'USD',
        'direction': 'expense',
        'due_date': '2026-12-28',
        'amount': '50',
        'account_id': null,
      },
      {
        'key': 'income1',
        'kind': 'manual',
        'currency': 'USD',
        'direction': 'income',
        'due_date': '2026-12-29',
        'amount': '200',
        'account_id': null,
      },
      {
        'key': 'service3',
        'kind': 'service',
        'currency': 'USD',
        'direction': 'expense',
        'due_date': '2027-01-02',
        'amount': '600',
        'account_id': null,
      },
      {
        'key': 'manual2',
        'kind': 'manual',
        'currency': 'USD',
        'direction': 'expense',
        'due_date': '2027-01-03',
        'amount': '25',
        'account_id': null,
      },
    ],
  };
  final projected = projectCash(snapshot, {'cash'}, 'USD');
  check(
    projected.commitments == moneyCents('50') &&
        projected.available == moneyCents('950'),
    'Cash available excludes automatic subscriptions but retains manual obligations',
  );
  check(
    projected.unknown == 0,
    'Excluded variable service does not create unknown commitment warning',
  );
  check(
    projected.events.every((e) => e['kind'] != 'service'),
    'Services absent from projection movement list',
  );
  check(
    projected.daily.last == moneyCents('1125'),
    'Projected line excludes service costs throughout30days',
  );
  final next = nextMonthLoad(snapshot, 'USD');
  check(
    next.estimated == moneyCents('25') && next.events.length == 1,
    'Next-month load excludes services consistently',
  );
  check(
    (snapshot['events'] as List).length == 6,
    'Projection filtering never deletes source service records',
  );
  final side = [for (final g in mainMenuGroups) ...g.destinations];
  check(
    !side.contains(MenuDestination.categories) &&
        settingsMaintenanceDestinations.contains(MenuDestination.categories),
    'Categories move from sidebar to settings maintenance',
  );
  check(
    [...side, ...settingsMaintenanceDestinations].toSet().length ==
        MenuDestination.values.length,
    'Every destination remains reachable after reorganization',
  );
  check(
    settingsMaintenanceDestinations.toSet().length ==
        settingsMaintenanceDestinations.length,
    'No duplicate maintenance buttons',
  );
  print('OK $checks usability logic checks');
}
