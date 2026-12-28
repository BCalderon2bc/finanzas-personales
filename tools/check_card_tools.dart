import '../lib/features/credit_cards/card_tools_logic.dart';
import '../lib/utils/money.dart';

int checks = 0;
void check(bool value, String label) {
  if (!value) throw StateError(label);
  checks++;
  print('PASS $label');
}

void main() {
  check(
    cardToolTitles.length == 6 &&
        cardToolDescriptions.keys.toSet().containsAll(cardToolTitles.keys),
    'All six tools explain their financial scope',
  );
  check(
    estimatedClosingDate(DateTime(2024, 2, 29), 31) == DateTime(2024, 2, 29),
    'Closing day31 clamps to leap February',
  );
  check(
    estimatedClosingDate(DateTime(2026, 2, 28), 31) == DateTime(2026, 2, 28),
    'Closing day31 clamps to ordinary February',
  );
  check(
    estimatedClosingDate(DateTime(2026, 12, 18), 17) == DateTime(2027, 1, 17),
    'Purchase after cut belongs to estimated next cycle across year boundary',
  );
  check(
    estimatedClosingDate(DateTime(2026, 12, 17), '17.000000') ==
        DateTime(2026, 12, 17),
    'Exact numeric condition text accepted',
  );
  check(
    estimatedClosingDate(DateTime(2026, 12, 17), null) == null,
    'Missing closing day does not invent a date',
  );
  check(
    estimatedClosingDate(DateTime(2026, 12, 17), 32) == null,
    'Invalid closing day rejected',
  );
  final confirmed = cardCycleInfo({
    'date': '2026-12-17',
    'confirmed_cut': '2027-01-17',
    'billed_statement_id': 'cut',
  }, 17);
  check(
    confirmed.confirmed && confirmed.date == DateTime(2027, 1, 17),
    'Bank-confirmed cut takes precedence over computed cycle',
  );
  final voided = cardCycleInfo({
    'date': '2026-12-17',
    'confirmed_cut': '2027-01-17',
    'billed_statement_id': 'cut',
    'cut_voided': true,
  }, 17);
  check(
    voided.voided && !voided.confirmed && voided.date == null,
    'Voided cut cannot remain bank-confirmed',
  );
  final posted = cardCycleInfo({
    'date': '2026-12-16',
    'posted_on': '2026-12-18',
    'conditions': {'closing_day': '17'},
  }, 17);
  check(
    !posted.confirmed &&
        posted.date == DateTime(2027, 1, 17) &&
        posted.historical,
    'Posting date controls reference cycle without changing transaction date',
  );
  final fallback = cardCycleInfo({'date': '2026-12-16'}, 17);
  check(
    !fallback.historical && fallback.nearCut && !fallback.confirmed,
    'No recorded history clearly remains an unconfirmed current-day reference',
  );
  final changed = changedConditionKeys(
    {'credit_limit': '100.000000', 'currency': 'USD', 'annual_fee': '0.000000'},
    {'credit_limit': '200.000000', 'currency': 'USD', 'annual_fee': '5.000000'},
  );
  check(
    changed.join(',') == 'credit_limit,annual_fee',
    'History shows changed monetary conditions without repeating unchanged currency',
  );
  check(
    changedConditionKeys(
      {'credit_limit': '100.000000'},
      {'credit_limit': '100.000000'},
    ).isEmpty,
    'Unchanged condition values do not fabricate differences',
  );
  check(
    formatMoneyCents(moneyCents('13.150684'), 'USD') == r'$13.15',
    'New tools keep normal two-decimal rounding',
  );
  print('OK $checks card tools logic checks');
}
