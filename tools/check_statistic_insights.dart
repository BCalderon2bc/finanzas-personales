import 'dart:async';
import '../lib/features/statistics/insights/insight_logic.dart';
import '../lib/features/statistics/insights/insight_cache.dart';
import '../lib/data/productivity_logic.dart';
import '../lib/utils/money.dart';

int checks = 0;
void check(bool ok, String label) {
  if (!ok) throw StateError(label);
  checks++;
  print('PASS $label');
}

Future<void> main() async {
  check(insightTitles.length == 9, 'Nine statistics summaries');
  final old = ['upcoming', 'metrics', 'health', 'weekly'];
  final order = orderedHome(old);
  check(
    old.join(',') == 'upcoming,metrics,health,weekly',
    'Preference migration never mutates saved input',
  );
  check(order.toSet().length == order.length, 'No duplicated section IDs');
  check(
    order.take(5).join(',') ==
        'upcoming,metrics,financial_status,health,weekly',
    'Existing ordering preserved including prior migration',
  );
  check(
    order.where((id) => id.startsWith('brief_')).join(',') ==
        'brief_until_income,brief_changes,brief_review',
    'Three compact briefs append after existing sections',
  );
  check(
    hiddenHome({
      'dashboard_hidden': ['weekly', 'health'],
      'dashboard_order': old,
    }).contains('weekly'),
    'Existing hidden sections preserved',
  );
  check(
    !hiddenHome({}).contains('insight_comparison'),
    'New summaries visible by default',
  );
  final custom = orderedHome(['insight_calendar', 'metrics', 'insight_wealth']);
  check(
    custom.first == 'insight_calendar' && custom[2] == 'insight_wealth',
    'New sections accept custom positions',
  );
  check(
    hiddenHome({
      'dashboard_hidden': ['insight_calendar'],
    }).contains('insight_calendar'),
    'New sections may be hidden',
  );
  check(
    insightThrough(DateTime(2024, 2), DateTime(2024, 3, 5)) ==
        DateTime(2024, 2, 29),
    'Historical leap February ends on 29',
  );
  check(
    insightThrough(DateTime(2025, 2), DateTime(2025, 3, 5)) ==
        DateTime(2025, 2, 28),
    'Ordinary February ends on 28',
  );
  check(
    insightThrough(DateTime(2026, 12), DateTime(2026, 12, 26, 23)) ==
        DateTime(2026, 12, 26),
    'Current month stops on today',
  );
  final totals = insightTotals({
    'totals': [
      {
        'current': true,
        'income': '100.000001',
        'expense': '12.340001',
        'skipped': 2,
      },
    ],
  }, true);
  check(
    totals.income == 100000001 && totals.expense == 12340001,
    'Six decimal precision retained from SQL text',
  );
  check(totals.skipped == 2, 'Incomplete conversion count retained');
  check(
    insightTotals({}, false).income == 0,
    'Empty comparison is zero, not a crash',
  );
  check(
    formatMoneyCents(moneyCents('4000.004450'), 'NIO').contains('4,000.00'),
    'Balances use normal rounding',
  );
  check(
    formatMoneyCents(moneyCents('24.635'), 'USD').contains('24.64'),
    'Half-cent rounds normally',
  );
  check(
    insightExplanation('costs').contains('nunca se suma dos veces'),
    'Insurance rule explained',
  );
  check(
    insightExplanation('wealth').contains('no reconstruye'),
    'Missing history is disclosed',
  );
  var reads = 0;
  final cache = InsightCache<int>(capacity: 2);
  final complete = Completer<int>();
  final first = cache.get('userA|rev1|flows', () {
    reads++;
    return complete.future;
  });
  final second = cache.get('userA|rev1|flows', () {
    reads++;
    return Future.value(2);
  });
  check(
    identical(first, second) && reads == 1,
    'Comparison and calendar share in-flight query',
  );
  complete.complete(1);
  check(await second == 1, 'Shared query delivers same result');
  await cache.get('userB|rev1|flows', () {
    reads++;
    return Future.value(3);
  });
  check(reads == 2, 'User identity separates cached data');
  await cache.get('userA|rev2|flows', () {
    reads++;
    return Future.value(4);
  });
  await cache.get('userA|rev1|flows', () {
    reads++;
    return Future.value(5);
  });
  check(reads == 4, 'Bounded cache discards old entries');
  cache.clear();
  await cache.get('userA|rev1|flows', () {
    reads++;
    return Future.value(6);
  });
  check(reads == 5, 'Refresh invalidates cached data');
  try {
    await cache.get('failed', () => Future.error(StateError('network')));
  } catch (_) {}
  await Future<void>.delayed(Duration.zero);
  check(
    await cache.get('failed', () => Future.value(7)) == 7,
    'Network errors can be retried',
  );
  print('ALL $checks INSIGHT CLIENT CHECKS PASSED');
}
