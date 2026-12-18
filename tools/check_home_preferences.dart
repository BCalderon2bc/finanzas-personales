import '../lib/data/productivity_logic.dart';

void check(bool value, String name) {
  if (!value) throw StateError(name);
  print('PASS $name');
}

void main() {
  check(
    orderedHome(null).join(',') == homeSections.keys.join(','),
    'Existing users retain default order',
  );
  check(
    orderedHome(['weekly', 'metrics', 'weekly', 'unknown']).join(',') ==
        'weekly,metrics,health,panels,extras,payments,cards,upcoming',
    'Order deduplicates and preserves new sections',
  );
  check(
    orderedHome('old malformed preference').length == homeSections.length,
    'Malformed preference does not break home',
  );
  check(
    orderedHome(homeSections.keys.toList().reversed.toList()).first ==
        'upcoming',
    'Custom order retained',
  );
  check(
    reminderKinds.keys.toSet().containsAll([
      'card_cut',
      'card_due',
      'installment',
      'debt',
      'receivable',
      'service',
    ]),
    'Reminder settings cover requested obligations',
  );
  print('HOME PREFERENCE TESTS PASSED');
}
