import 'dashboard_period.dart';
import '../../utils/money.dart';
import '../../data/exchange_rate.dart';
import '../credit_cards/credit_card_balances.dart';

class WeeklyAccountTotals {
  WeeklyAccountTotals(this.start, this.end);
  final DateTime start, end;
  int income = 0, expense = 0;
}

List<WeeklyAccountTotals> weeklyAccountTotals(
  DashboardPeriod period,
  Iterable<Map<String, dynamic>> transactions,
  String currency,
) {
  final result = <WeeklyAccountTotals>[];
  // Calendar days avoid DST shifts; intervals start at the selected range.
  var day = DateTime.utc(
    period.start.year,
    period.start.month,
    period.start.day,
  );
  final until = DateTime.utc(period.end.year, period.end.month, period.end.day);
  while (!day.isAfter(until)) {
    var end = day.add(const Duration(days: 6));
    if (end.isAfter(until)) end = until;
    result.add(
      WeeklyAccountTotals(
        DateTime(day.year, day.month, day.day),
        DateTime(end.year, end.month, end.day),
      ),
    );
    day = day.add(const Duration(days: 7));
  }
  for (final tx in transactions) {
    if (tx['currency'] != currency ||
        tx['account_id'] == null ||
        tx['is_voided'] == true)
      continue;
    final type = '${tx['transaction_type']}'.trim().toLowerCase();
    if (type != 'income' && type != 'expense') continue;
    final date = DateTime.tryParse('${tx['transaction_date']}')?.toLocal();
    if (date == null || !period.contains(date)) continue;
    final offset = DateTime.utc(date.year, date.month, date.day)
        .difference(
          DateTime.utc(period.start.year, period.start.month, period.start.day),
        )
        .inDays;
    final bucket = result[offset ~/ 7];
    if (type == 'income')
      bucket.income += moneyCents(tx['amount']);
    else
      bucket.expense += moneyCents(tx['amount']);
  }
  return result;
}

class CardUsageVisual {
  CardUsageVisual(
    this.card,
    Iterable<Map<String, dynamic>> tx,
    Iterable<Map<String, dynamic>> holds,
    String currency,
  ) {
    final own = [
      for (final t in tx)
        if ('${t['credit_card_id']}' == '${card['id']}') t,
    ];
    final active = [
      for (final h in holds)
        if ('${h['credit_card_id']}' == '${card['id']}' &&
            h['status'] == 'active')
          {...h, 'transaction_type': 'pending_purchase'},
    ];
    final processed = cardUsed(card, own),
        combined = cardUsed(card, [...own, ...active]);
    final base = '${card['currency']}';
    final rate = ExchangeRate.tryParse('${card['limit_exchange_rate']}');
    int? convert(int? value) => value == null
        ? null
        : base == currency
        ? value
        : rate?.convert(value, base, currency);
    limit = convert(moneyCents(card['credit_limit']));
    used = convert(processed);
    pending = convert(
      combined == null || processed == null ? null : combined - processed,
    );
    available = convert(cardAvailable(card, combined));
    ratio = combined == null || moneyCents(card['credit_limit']) <= 0
        ? null
        : combined / moneyCents(card['credit_limit']);
  }
  final Map<String, dynamic> card;
  late final int? limit, used, pending, available;
  late final double? ratio;
}

List<Map<String, dynamic>> weeklyBarMovements(
  DashboardPeriod period,
  Iterable<Map<String, dynamic>> transactions,
  String currency,
  String type,
) {
  final result = transactions.where((tx) {
    if (tx['currency'] != currency ||
        tx['account_id'] == null ||
        tx['is_voided'] == true ||
        '${tx['transaction_type']}'.trim().toLowerCase() != type)
      return false;
    final date = DateTime.tryParse('${tx['transaction_date']}')?.toLocal();
    return date != null && period.contains(date);
  }).toList();
  result.sort((a, b) {
    final date = '${b['transaction_date']}'.compareTo(
      '${a['transaction_date']}',
    );
    return date != 0 ? date : '${a['id']}'.compareTo('${b['id']}');
  });
  return result;
}

String comparisonCardLabel(Map<String, dynamic> card) {
  final institution = card['financial_institutions'];
  final bank = institution is Map ? '${institution['name'] ?? ''}'.trim() : '';
  final digits = '${card['card_reference'] ?? ''}'.replaceAll(
    RegExp(r'\D'),
    '',
  );
  final last = digits.isEmpty
      ? ''
      : digits.substring(digits.length > 4 ? digits.length - 4 : 0);
  return '${bank.isEmpty ? 'Banco sin asignar' : bank}${last.isEmpty ? '' : ' · ••$last'}';
}

int compareCardVisualLimits(CardUsageVisual a, CardUsageVisual b) {
  if (a.limit == null && b.limit != null) return 1;
  if (a.limit != null && b.limit == null) return -1;
  final value = (b.limit ?? 0).compareTo(a.limit ?? 0);
  return value != 0
      ? value
      : comparisonCardLabel(a.card).compareTo(comparisonCardLabel(b.card));
}

/// Cash-flow projection only; never inserts or changes accounting records.
/// fee_amount already includes insurance in the payment RPCs.
List<Map<String, dynamic>> weeklyAccountRows(
  Iterable<Map<String, dynamic>> transactions,
  Iterable<Map<String, dynamic>> payments,
  Iterable<Map<String, dynamic>> debts,
) {
  final live = payments
      .where((p) => p['is_voided'] != true && p['account_id'] != null)
      .toList();
  final linked = {
    for (final p in live)
      if (p['linked_transaction_id'] != null) '${p['linked_transaction_id']}',
  };
  final names = {
    for (final d in debts)
      '${d['id']}': '${d['description'] ?? d['creditor_name'] ?? 'Préstamo'}',
  };
  return [
    for (final tx in transactions)
      if (!linked.contains('${tx['id']}') && tx['source'] != 'debt_payment')
        {
          ...tx,
          '_original_transaction_type': tx['transaction_type'],
          if (['income', 'deposit'].contains(tx['transaction_type']))
            'transaction_type': 'income',
          if ([
            'expense',
            'withdrawal',
            'card_payment',
          ].contains(tx['transaction_type']))
            'transaction_type': 'expense',
        },
    for (final p in live)
      {
        'id': 'debt-payment:${p['id']}',
        'account_id': p['account_id'],
        'currency': p['currency'],
        'transaction_type': 'expense',
        'transaction_date': p['payment_date'],
        'amount': debtPaymentTotalCents(p) / moneyScale,
        'description': names['${p['debt_id']}'] ?? 'Préstamo',
        'source': 'debt_payment',
        'reference': p['reference'],
      },
  ];
}

List<Map<String, dynamic>> weeklyPaymentRows(
  Iterable<Map<String, dynamic>> debtPayments,
  Iterable<Map<String, dynamic>> cardPayments,
  Iterable<Map<String, dynamic>> debts,
  Iterable<Map<String, dynamic>> cards,
  String source,
) {
  final names = {for (final c in cards) '${c['id']}': comparisonCardLabel(c)};
  return [
    if (source != 'card') ...weeklyAccountRows([], debtPayments, debts),
    if (source != 'debt')
      for (final p in cardPayments)
        if (p['transaction_type'] == 'payment' &&
            p['is_voided'] != true &&
            p['account_id'] != null)
          {
            'id': 'card-payment:${p['id']}',
            'account_id': p['account_id'],
            'currency': p['account_debit_currency'] ?? p['currency'],
            'transaction_type': 'expense',
            'transaction_date': p['transaction_date'],
            'amount': p['account_debit_amount'] ?? p['amount'],
            'description': names['${p['credit_card_id']}'] ?? 'Tarjeta',
            'source': 'credit_card_payment',
          },
  ];
}
