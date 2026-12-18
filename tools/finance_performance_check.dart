import 'dart:convert';
import 'dart:io';
import '../lib/data/receivable_loan_logic.dart';
import '../lib/features/dashboard/dashboard_aggregation.dart';
import '../lib/features/dashboard/dashboard_models.dart';
import '../lib/features/credit_cards/credit_card_balances.dart';
import '../lib/utils/money.dart';

List<Map<String, dynamic>> rows(dynamic value) => [
  for (final r in value as List) Map<String, dynamic>.from(r as Map),
];
void check(bool value, String label) {
  if (!value) throw StateError(label);
  print('PASS $label');
}

Map<String, Object?> summary(DashboardCurrency c) => {
  'cash': c.cash,
  'income': c.income,
  'expense': c.expense,
  'accountIncome': c.accountIncome,
  'accountExpense': c.accountExpense,
  'previousIncome': c.previousIncome,
  'previousExpense': c.previousExpense,
  'loans': c.loans,
  'cardDebt': c.cardDebt,
  'cardCredit': c.cardCredit,
  'available': c.cardAvailable,
  'known': c.cardKnown,
  'exceededBudgets': c.exceededBudgets,
  'movements': c.movements,
  'categories': c.categories,
};
void main() {
  final fixture = jsonDecode(
    File('tools/finance_performance_fixture.json').readAsStringSync(),
  );
  final r = fixture['raw'], c = fixture['compact'];
  final accounts = rows(r['accounts']),
      cards = rows(r['cards']),
      cardTx = rows(r['cardTransactions']);
  final payments = rows(r['debtPayments']);
  final linked = payments
      .where(
        (p) => p['is_voided'] != true && p['linked_transaction_id'] != null,
      )
      .map((p) => p['linked_transaction_id'])
      .toSet();
  final transactions = [
    ...rows(r['transactions']).where((t) => !linked.contains(t['id'])),
    for (final t in rows(r['fx']))
      {...t, 'source': 'fx_transfer', 'transaction_type': 'transfer'},
    for (final t in cardTx.where(
      (t) =>
          t['charge_kind'] == 'cash_advance' &&
          t['is_voided'] != true &&
          t['cash_advance_account_id'] != null,
    ))
      {
        ...t,
        'source': 'card_cash_advance_deposit',
        'account_id': t['cash_advance_account_id'],
        'transaction_type': 'deposit',
        'amount':
            (moneyCents(t['amount']) - moneyCents(t['cash_advance_fee'] ?? 0)) /
            moneyScale,
        'description': t['description'] == null
            ? 'Efectivo recibido de tarjeta'
            : 'Efectivo recibido de tarjeta · ${t['description']}',
      },
    ...receivableAccountMovements(rows(r['loans']), rows(r['loanPayments'])),
  ];
  final balances = calculateBalances(
    accounts,
    transactions,
    cardPayments: cardTx
        .where(
          (t) => t['transaction_type'] == 'payment' && t['is_voided'] != true,
        )
        .toList(),
    debtPayments: payments.where((p) => p['is_voided'] != true).toList(),
  );
  final serverBalances = {
    for (final b in rows(c['balances']))
      '${b['account_id']}': moneyCents(b['balance']),
  };
  for (final a in accounts)
    check(
      balances[a['id']] == serverBalances[a['id']],
      'Account ${a['name']} matches legacy',
    );
  final period = DashboardPeriod(DateTime(2026, 12, 1), DateTime(2026, 12, 31));
  final legacy = buildDashboardOverview(
    period,
    rows: [
      accounts,
      transactions,
      [],
      rows(r['budgets']),
      rows(r['debts']),
      payments,
      cards,
      cardTx,
    ],
    today: DateTime(2026, 12, 16),
  );
  final compact = buildDashboardOverview(
    period,
    rows: [
      accounts,
      rows(c['transactions']),
      [],
      rows(c['budgets']),
      rows(r['debts']),
      rows(c['debtPayments']),
      cards,
      rows(c['cards']),
    ],
    today: DateTime(2026, 12, 16),
    accountBalances: serverBalances,
    budgetSpending: {
      for (final b in rows(c['budgets']))
        '${b['id']}': moneyCents(b['spent_amount']),
    },
  );
  for (final currency in ['USD', 'NIO']) {
    final a = summary(legacy.currencies[currency]!);
    final b = summary(compact.currencies[currency]!);
    for (final key in a.keys)
      check(
        key == 'categories'
            ? ((a[key] as Map).length == (b[key] as Map).length &&
                  (a[key] as Map).keys.every(
                    (k) => (a[key] as Map)[k] == (b[key] as Map)[k],
                  ))
            : jsonEncode(a[key]) == jsonEncode(b[key]),
        'Dashboard $currency $key',
      );
  }
  check(
    legacy.events.length == compact.events.length,
    'All visible event identities preserved',
  );
  final legacyIds = legacy.events.map((e) => e.id).toSet();
  check(
    compact.events.every((e) => legacyIds.contains(e.id)),
    'No summary event leaks into UI',
  );
  for (final card in cards) {
    for (final currency in ['USD', 'NIO'])
      check(
        cardBalance(card, cardTx, currency) ==
            cardBalance(card, rows(c['cards']), currency),
        'Card balance $currency',
      );
    check(
      cardUsed(card, cardTx) == cardUsed(card, rows(c['cards'])),
      'Card shared limit',
    );
  }
  check(
    legacy.budgets.single['spent_cents'] ==
        compact.budgets.single['spent_cents'],
    'Full budget range amount',
  );
  print('PERFORMANCE PARITY PASSED');
}
