import '../lib/features/credit_cards/card_payment_sheet_sort.dart';
import '../lib/data/card_statement_logic.dart';
import '../lib/data/exchange_rate.dart';
import '../lib/utils/money.dart';

int checks = 0;
void check(bool ok, String label) {
  if (!ok) throw StateError(label);
  checks++;
  print('PASS $label');
}

StatementProgress cut(
  String id,
  String currency,
  String balance, {
  String? minimum = '1',
  String? due = '2027-01-05',
  bool known = true,
}) => StatementProgress(
  statement: {
    'id': id,
    'currency': currency,
    'balance_due': balance,
    'minimum_due': minimum,
    'due_date': due,
  },
  paid: 0,
  remaining: known ? moneyCents(balance) : null,
  minimumRemaining: known && minimum != null ? moneyCents(minimum) : null,
  known: known,
);
CardPaymentRow row(
  String id,
  String bank,
  List<StatementProgress> cuts, {
  String reference = '0001',
}) => (
  card: {
    'id': id,
    'name': id,
    'financial_institutions': {'name': bank},
    'card_reference': reference,
  },
  cuts: cuts,
);
void main() {
  final rate = ExchangeRate.tryParse('36')!;
  final a = row('a', 'Ávanz', [
    cut('aUSD', 'USD', '10'),
    cut('aNIO', 'NIO', '360'),
  ]);
  final b = row('b', 'BAC', [
    cut('bUSD', 'USD', '30', minimum: '10', due: '2026-12-30'),
  ]);
  final f = row('f', 'Ficohsa', [cut('fUSD', 'USD', '5')]);
  final rows = [f, b, a];
  check(
    sortedCardPaymentRows(rows).map((r) => r.card['id']).join(',') == 'a,b,f',
    'Bank A-Z is default, with normalized accents',
  );
  check(
    rows.map((r) => r.card['id']).join(',') == 'f,b,a',
    'Sorting does not mutate input list',
  );
  check(
    sheetPaymentAmount(a, 'USD', rate, CardSheetAmount.total) == 20000000,
    'Mixed native cuts compare as20USD, not370',
  );
  check(
    sheetPaymentAmount(a, 'NIO', rate, CardSheetAmount.total) == 720000000,
    'NIO comparison converts USD once and retains NIO',
  );
  check(
    sortedCardPaymentRows(
          rows,
          order: CardSheetOrder.highest,
          rate: rate,
        ).map((r) => r.card['id']).join(',') ==
        'b,a,f',
    'Highest payment first uses converted outstanding total',
  );
  check(
    sortedCardPaymentRows(
          rows,
          order: CardSheetOrder.lowest,
          rate: rate,
        ).map((r) => r.card['id']).join(',') ==
        'f,a,b',
    'Lowest payment first reverses amount order',
  );
  check(
    sheetPaymentAmount(b, 'USD', rate, CardSheetAmount.minimum) == 10000000,
    'Minimum basis remains distinct from full statement balance',
  );
  check(
    sortedCardPaymentRows(rows, order: CardSheetOrder.due).first.card['id'] ==
        'b',
    'Existing closest due date order retained',
  );
  final unknown = row('u', 'AAA', [cut('u', 'USD', '1', known: false)]);
  check(
    sortedCardPaymentRows(
          [unknown, b],
          order: CardSheetOrder.highest,
          rate: rate,
        ).last.card['id'] ==
        'u',
    'Unknown total last when descending',
  );
  check(
    sortedCardPaymentRows(
          [unknown, b],
          order: CardSheetOrder.lowest,
          rate: rate,
        ).last.card['id'] ==
        'u',
    'Unknown total last when ascending',
  );
  check(
    sheetPaymentAmount(a, 'USD', null, CardSheetAmount.total) == null,
    'Missing FX rate never silently drops foreign-currency debt',
  );
  check(
    sheetPaymentAmount(b, 'USD', null, CardSheetAmount.total) == 30000000,
    'Same-currency sorting still works without FX rate',
  );
  final missingMinimum = row('m', 'Missing', [
    cut('m', 'USD', '50', minimum: null),
  ]);
  check(
    sheetPaymentAmount(missingMinimum, 'USD', rate, CardSheetAmount.minimum) ==
        null,
    'Missing minimum does not become zero',
  );
  check(
    sheetPaymentAmount(missingMinimum, 'USD', rate, CardSheetAmount.total) ==
        50000000,
    'Missing minimum does not prevent known total sorting',
  );
  final settled = row('s', 'Settled', [cut('s', 'USD', '0', minimum: null)]);
  check(
    sheetPaymentAmount(settled, 'USD', rate, CardSheetAmount.minimum) == 0,
    'Covered statement contributes zero without requiring a minimum',
  );
  final t1 = row('x', 'BAC', [], reference: '0002'),
      t2 = row('y', 'BAC', [], reference: '0001');
  check(
    sortedCardPaymentRows([t1, t2]).first.card['id'] == 'y',
    'Bank ties resolve by reference consistently',
  );
  check(
    sortedCardPaymentRows(
          [a, b],
          order: CardSheetOrder.highest,
          rate: ExchangeRate.tryParse('18'),
        ).first.card['id'] ==
        'a',
    'Equal amounts resolve by bank rather than unstable order',
  );
  final huge = row('h', 'Huge', [
    cut('h', 'USD', moneyDecimal(maxExactMoneyUnits)),
  ]);
  check(
    sheetPaymentAmount(huge, 'NIO', rate, CardSheetAmount.total) == null,
    'Overflow in comparison becomes unavailable, not imprecise',
  );
  check(
    sheetPaymentAmount(a, 'EUR', rate, CardSheetAmount.total) == null,
    'Unsupported comparison currency is not invented',
  );
  check(
    a.cuts.first.statement['currency'] == 'USD' &&
        a.cuts.last.statement['currency'] == 'NIO',
    'Sorting preserves original currencies for actual payments',
  );
  print('OK $checks card payment sheet checks');
}
