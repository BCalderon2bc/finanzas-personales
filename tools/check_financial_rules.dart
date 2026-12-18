import '../lib/features/dashboard/dashboard_aggregation.dart';
import '../lib/features/dashboard/dashboard_models.dart';
import '../lib/features/dashboard/dashboard_conversion.dart';
import '../lib/features/dashboard/dashboard_financial_flows.dart';
import '../lib/features/statistics/statistics_summary.dart';
import '../lib/data/exchange_rate.dart';
import '../lib/data/export_report_models.dart';
import '../lib/data/card_export_reports.dart';
import '../lib/utils/money.dart';

void check(bool pass, String name) {
  if (!pass) throw StateError(name);
  print('PASS $name');
}

const scale = moneyScale;
final period = DashboardPeriod.forMonth(DateTime(2026, 12));
final accounts = <Map<String, dynamic>>[
  {
    'id': 'usd',
    'currency': 'USD',
    'name': 'USD',
    'opening_balance': 0,
    'is_active': true,
  },
  {
    'id': 'nio',
    'currency': 'NIO',
    'name': 'NIO',
    'opening_balance': 0,
    'is_active': true,
  },
];
final cards = <Map<String, dynamic>>[
  {
    'id': 'card',
    'currency': 'USD',
    'name': 'Card',
    'credit_limit': 1000,
    'opening_balance': 0,
    'opening_balance_usd': 0,
    'opening_balance_nio': 0,
    'limit_exchange_rate': 99,
    'is_active': true,
    'financial_institutions': {'name': 'Banco'},
  },
];
Map<String, dynamic> card(
  String id,
  String type,
  num amount, {
  String currency = 'USD',
  String day = '2026-12-16',
  Map<String, dynamic> extra = const {},
}) => {
  'id': id,
  'credit_card_id': 'card',
  'currency': currency,
  'transaction_type': type,
  'amount': amount,
  'transaction_date': day,
  'category_id': 'food',
  ...extra,
};
Map<String, dynamic> account(
  String id,
  String type,
  num amount, {
  String currency = 'USD',
  String day = '2026-12-16',
  Map<String, dynamic> extra = const {},
}) => {
  'id': id,
  'account_id': currency == 'USD' ? 'usd' : 'nio',
  'currency': currency,
  'transaction_type': type,
  'amount': amount,
  'transaction_date': day,
  'category_id': 'food',
  ...extra,
};
DashboardOverview build(
  List<Map<String, dynamic>> tx,
  List<Map<String, dynamic>> cc, {
  List<Map<String, dynamic>> payments = const [],
  List<Map<String, dynamic>> budgets = const [],
}) => buildDashboardOverview(
  period,
  rows: [
    accounts,
    tx,
    [
      {'id': 'food', 'name': 'Comida'},
    ],
    budgets,
    [
      {
        'id': 'debt',
        'currency': 'USD',
        'original_amount': 100,
        'status': 'active',
        'description': 'Préstamo',
      },
    ],
    payments,
    cards,
    cc,
  ],
  today: DateTime(2026, 12, 16),
);
void main() {
  final tx = [
    account('income', 'income', 1000),
    account('expense', 'expense', 5),
    account(
      'cash',
      'deposit',
      100,
      extra: {'source': 'card_cash_advance_deposit'},
    ),
    account(
      'oldcash',
      'deposit',
      50,
      day: '2026-11-15',
      extra: {'source': 'card_cash_advance_deposit'},
    ),
  ];
  final cc = [
    card('purchase', 'purchase', 100),
    card('refund', 'refund', 20),
    card(
      'cash',
      'purchase',
      110,
      extra: {'charge_kind': 'cash_advance', 'cash_advance_fee': 10},
    ),
    card('interest', 'interest', 2),
    card('payment', 'payment', 30),
    card('void', 'purchase', 999, extra: {'is_voided': true}),
    card('funding', 'purchase', 40, extra: {'is_receivable_funding': true}),
    card(
      'freecash',
      'purchase',
      10,
      extra: {'charge_kind': 'cash_advance', 'cash_advance_fee': 0},
    ),
    card('oldbuy', 'purchase', 10, day: '2026-11-15'),
    card('oldrefund', 'refund', 4, day: '2026-11-15'),
    card(
      'oldcash',
      'purchase',
      55,
      day: '2026-11-15',
      extra: {'charge_kind': 'cash_advance', 'cash_advance_fee': 5},
    ),
  ];
  final debt = <Map<String, dynamic>>[
    {
      'id': 'p',
      'debt_id': 'debt',
      'currency': 'USD',
      'principal_amount': 20,
      'interest_amount': 2,
      'fee_amount': 1,
      'insurance_amount': 1,
      'payment_date': '2026-12-16',
    },
  ];
  final data = build(
    tx,
    cc,
    payments: debt,
    budgets: [
      {
        'id': 'b',
        'category_id': 'food',
        'currency': 'USD',
        'month': '2026-12-01',
        'budget_amount': 200,
      },
    ],
  );
  final total = data.currencies['USD']!;
  check(
    total.income == 1000 * scale,
    'Refund and borrowed cash are not income',
  );
  check(
    total.expense == 100 * scale,
    'Expenses include net purchases, withdrawal fee and debt costs only',
  );
  check(total.net == 900 * scale, 'Refund improves result once');
  check(
    total.previousExpense == 11 * scale && total.previousIncome == 0,
    'Previous period uses same rules',
  );
  check(
    total.categories.values.fold<int>(0, (a, b) => a + b) == total.expense,
    'Category sum matches header',
  );
  check(
    data.budgets.single['spent_cents'] == 97 * scale,
    'Budget counts fee, not borrowed principal',
  );
  check(
    total.accountIncome == 1000 * scale && total.accountExpense == 5 * scale,
    'Accounts-only health retains its scope',
  );
  final expenses = dashboardFinancialEvents(data, 'expense');
  check(
    !expenses.any(
      (e) =>
          e.id == 'card:payment' ||
          e.id == 'card:void' ||
          e.id == 'card:funding' ||
          e.id == 'card:freecash',
    ),
    'Expense detail excludes payments, voids, funding and zero fee',
  );
  check(
    expenses.singleWhere((e) => e.id == 'card:cash').cents == 10 * scale,
    'Withdrawal detail shows only fee',
  );
  check(
    expenses.singleWhere((e) => e.id == 'debt:p').cents == 3 * scale,
    'Debt expense detail excludes principal and does not duplicate insurance',
  );
  check(
    data.events.singleWhere((e) => e.id == 'card:cash').cents == 110 * scale,
    'Recent activity preserves original debt movement',
  );
  final chart = dashboardCardExpenseEvents(
    movements: cc,
    cards: cards,
    currency: 'USD',
    period: period,
  );
  check(
    chart.length == 4 &&
        chart.fold<int>(
              0,
              (sum, e) => sum + (e.flow < 0 ? e.cents : -e.cents),
            ) ==
            92 * scale,
    'Card donut detail matches exact net spending',
  );
  final export = normalizeExportMovements(
    accountMovements: tx,
    cardMovements: cc,
    debtPayments: debt,
    accounts: accounts,
    cards: cards,
    debts: [
      {'id': 'debt', 'description': 'Préstamo'},
    ],
    categories: [
      {'id': 'food', 'name': 'Comida'},
    ],
  );
  final currentExport = export.where((e) => period.contains(e.date));
  check(
    currentExport.fold<int>(0, (s, e) => s + e.income) == total.income &&
        currentExport.fold<int>(0, (s, e) => s + e.expense) == total.expense,
    'Export and dashboard apply same financial rules',
  );
  final cardReport = creditCardExpensesExport(
    cards: cards,
    movements: cc,
    start: period.start,
    end: period.end,
    generatedAt: DateTime(2026, 12, 16),
  );
  check(
    cardReport.totals
            .singleWhere((t) => t.currency == 'USD' && t.label == 'Gasto neto')
            .cents ==
        92 * scale,
    'Card PDF/export counts only withdrawal fee',
  );
  final fx = build(
    [
      account('a', 'expense', 20, extra: {'exchange_rate': 40}),
      account('b', 'expense', 10),
      account('c', 'expense', 100, currency: 'NIO'),
      account('i', 'income', 5, extra: {'exchange_rate': 41}),
      account(
        'old',
        'expense',
        10,
        day: '2026-11-15',
        extra: {'exchange_rate': 39},
      ),
    ],
    [
      card('d', 'purchase', 2, extra: {'payment_exchange_rate': 42}),
      card('r', 'refund', 1, extra: {'payment_exchange_rate': 43}),
    ],
  );
  final rate = ExchangeRate.tryParse('36.62')!;
  final nio = convertDashboard(fx, 'NIO', rate),
      usd = convertDashboard(fx, 'USD', rate);
  check(
    nio.currencies['NIO']!.expense == 1307200000,
    'NIO header uses each movement rate then app fallback',
  );
  check(nio.currencies['NIO']!.income == 205 * scale, 'Income uses own rate');
  check(
    nio.currencies['NIO']!.previousExpense == 390 * scale,
    'Previous period uses movement rate',
  );
  for (final view in [nio, usd]) {
    final currency = view == nio ? 'NIO' : 'USD',
        t = view.currencies[view == nio ? 'NIO' : 'USD']!;
    check(
      t.categories.values.fold<int>(0, (a, b) => a + b) == t.expense,
      'Converted categories equal header $currency',
    );
    check(
      view.totalParts['expense']!.fold<int>(0, (sum, p) => sum + p.cents) ==
          t.expense,
      'Converted breakdown equals header $currency',
    );
    final sum =
        dashboardFinancialEvents(
          view,
          'expense',
          targetCurrency: currency,
          appRate: rate,
        ).fold<int>(
          0,
          (s, e) =>
              s +
              (e.flow < 0 ? 1 : -1) * dashboardEventAmount(view, e, currency)!,
        );
    check(
      sum == t.expense,
      'Original-currency detail reconciles to header $currency',
    );
  }
  check(
    identical(nio.events.first, fx.events.first) &&
        fx.events.any((e) => e.currency == 'USD'),
    'Conversion preserves original recent activity',
  );
  final tiny = build([], [
    for (var i = 0; i < 3; i++)
      card(
        'tiny$i',
        'purchase',
        0.000001,
        extra: {'payment_exchange_rate': 1.5},
      ),
  ]);
  final tinyView = convertDashboard(tiny, 'NIO', rate);
  final tinyCard = tiny.cardSpending.fold<int>(
    0,
    (sum, p) =>
        sum + (p.cardExchangeRate ?? rate).convert(p.cents, p.currency, 'NIO'),
  );
  check(
    tinyView.currencies['NIO']!.expense == 6 && tinyCard == 6,
    'Per-record rounding matches card chart and header',
  );
  final fxExport = normalizeExportMovements(
    accountMovements: fx.transactions,
    cardMovements: fx.creditCardTransactions,
    debtPayments: [],
    accounts: accounts,
    cards: cards,
    categories: [
      {'id': 'food', 'name': 'Comida'},
    ],
    debts: [],
  );
  final statistics = StatisticsSummary(
    movements: fxExport,
    categories: {'food': 'Comida'},
    start: period.start,
    end: period.end,
    currency: 'NIO',
    rate: rate,
  );
  check(
    statistics.netExpenses == nio.currencies['NIO']!.expense &&
        statistics.income == nio.currencies['NIO']!.income,
    'Statistics and dashboard use identical movement rates',
  );
  final serverBudget = budgetsReport(
    budgets: [
      {
        'id': 'server',
        'category_id': 'food',
        'month': '2026-12-01',
        'currency': 'USD',
        'budget_amount': 100,
        'spent_amount': '10.000001',
      },
    ],
    categories: [
      {'id': 'food', 'name': 'Comida'},
    ],
    movements: [],
    month: period.start,
    currency: 'USD',
    generatedAt: period.start,
  );
  check(
    serverBudget.tables.first.rows.single.any(
      (cell) => cell is MoneyCell && cell.cents == 10000001,
    ),
    'Budget export accepts exact server aggregate without history',
  );
  print('ALL FINANCIAL RULES PASSED');
}
