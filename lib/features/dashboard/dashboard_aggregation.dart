import '../tools/tools_logic.dart' show categoryParts;
import '../../data/card_spending.dart';
import '../../data/expense_report_categories.dart';
import '../../data/payment_agenda_labels.dart' show agendaCardLabel;
import '../../data/period_logic.dart';
import '../../utils/money.dart';
import '../credit_cards/credit_card_balances.dart';
import 'dashboard_models.dart';
import 'dashboard_financial_flows.dart';

DateTime _dashboardDate(dynamic value) {
  final date = DateTime.tryParse('$value')?.toLocal();

  if (date == null) {
    throw const FormatException('Hay un movimiento con fecha inválida.');
  }

  return date;
}

DashboardOverview buildDashboardOverview(
  DashboardPeriod period, {
  required List<List<DashboardRecord>> rows,
  required DateTime today,
  List<DashboardRecord> receivablePayments = const [],
  Map<String, int>? accountBalances,
  Map<String, int>? budgetSpending,
}) {
  final accounts = rows[0];
  final transactions = rows[1];
  final debts = rows[4];
  final cards = rows[6];

  final debtPayments = rows[5].where((p) => p['is_voided'] != true).toList();

  final cardTransactions = rows[7]
      .where((p) => p['is_voided'] != true)
      .toList();

  final cardPayments = cardTransactions
      .where(
        (p) =>
            '${p['transaction_type'] ?? ''}'.trim().toLowerCase() == 'payment',
      )
      .toList();

  final balances =
      accountBalances ??
      calculateBalances(
        accounts,
        transactions,
        cardPayments: cardPayments,
        debtPayments: debtPayments,
      );

  final data = DashboardOverview(
    DateTime(period.start.year, period.start.month),
    period: period,
  );
  data.transactions = transactions;
  data.debts = debts;
  data.debtPayments = debtPayments;
  data.creditCards = cards;
  data.creditCardTransactions = cardTransactions;
  data.cardSpending = cardSpendingForPeriod(
    cards: cards,
    movements: cardTransactions,
    start: period.start,
    end: period.end,
  );
  final previous = period.previous;
  today = DateTime(today.year, today.month, today.day);
  final monthlyExpenses = <String, int>{...?budgetSpending};

  final accountMap = {
    for (final account in accounts) account['id'].toString(): account,
  };

  final debtMap = {for (final debt in debts) debt['id'].toString(): debt};

  final cardMap = {for (final card in cards) card['id'].toString(): card};

  DashboardCurrency metric(String currency) {
    final result = data.currencies[currency];

    if (result == null) {
      throw StateError('Moneda no reconocida: $currency');
    }

    return result;
  }

  void addPart(String key, String label, int cents, String currency) {
    if (cents == 0) return;
    (data.totalParts[key] ??= []).add((
      label: label,
      cents: cents,
      currency: currency,
    ));
  }

  void expense(int cents, DateTime date, String currency, dynamic categoryId) {
    if (cents == 0) {
      return;
    }

    if (budgetSpending == null)
      for (final budget in rows[3]) {
        if (budget['category_id'] == categoryId &&
            budget['currency'] == currency &&
            includesDay(date, budgetStart(budget), budgetEnd(budget))) {
          final key = '${budget['id']}';
          monthlyExpenses[key] = (monthlyExpenses[key] ?? 0) + cents;
        }
      }
  }

  void event(DashboardEvent item) {
    if (period.contains(item.date)) {
      data.events.add(item);
      metric(item.currency).movements++;
    }
  }

  data.categoryNames.addAll(expenseReportCategoryLabels);
  for (final category in rows[2]) {
    final id = category['id'].toString();
    data.categoryNames[id] = category['name'].toString();
    data.categoryStyles[id] = category;
  }

  for (final account in accounts) {
    if (account['is_active'] != true) {
      continue;
    }

    final id = account['id'].toString();
    final currency = account['currency'].toString();
    final balance = balances[id] ?? moneyCents(account['opening_balance']);
    final total = metric(currency);

    final visibleBalance = balanceDisplayUnits(balance);
    total.cash += visibleBalance;
    total.activeAccounts++;
    addPart(
      'cash',
      account['name']?.toString().trim().isNotEmpty == true
          ? account['name'].toString().trim()
          : 'Cuenta',
      visibleBalance,
      currency,
    );

    data.accounts.add({...account, 'balance_cents': balance});
  }

  const nativeLabels = {
    'income': 'Ingreso',
    'expense': 'Gasto',
    'transfer': 'Transferencia',
    'deposit': 'Depósito',
    'withdrawal': 'Retiro',
    'adjustment': 'Ajuste',
    'refund': 'Devolución',
  };

  const positiveAccountTypes = {'income', 'deposit', 'refund'};

  for (final tx in transactions) {
    final currency = tx['currency'].toString();
    final type = '${tx['transaction_type'] ?? ''}'.trim().toLowerCase();
    final account = accountMap[tx['account_id'].toString()];

    if (account == null || account['currency'] != currency) {
      throw StateError('Un movimiento no coincide con la moneda de su cuenta.');
    }

    final destination = accountMap[tx['destination_account_id']?.toString()];

    if (type == 'transfer' &&
        (destination == null ||
            destination['currency'] !=
                (tx['destination_currency'] ?? currency))) {
      throw StateError(
        'Una transferencia tiene cuentas de monedas diferentes.',
      );
    }

    final date = _dashboardDate(tx['transaction_date']);
    final amount = moneyCents(tx['amount']);
    final description = tx['description']?.toString().trim() ?? '';
    final label = nativeLabels[type] ?? type;

    if (type == 'expense') {
      for (final part in categoryParts(tx)) {
        expense(
          moneyCents(part['amount']),
          date,
          currency,
          part['category_id'],
        );
      }
    }

    final detail = type == 'transfer'
        ? '${account['name']} → ${destination?['name']}'
        : '$label · ${account['name']}';

    final flow = positiveAccountTypes.contains(type)
        ? 1
        : ['expense', 'withdrawal'].contains(type)
        ? -1
        : 0;

    event(
      DashboardEvent(
        'account:${tx['id']}',
        date,
        description.isEmpty ? label : description,
        detail,
        currency,
        amount,
        flow,
        DashboardTarget.transactions,
        null,
        tx['category_id']?.toString(),
      ),
    );
  }

  for (final cobro in receivablePayments) {
    if (cobro['is_voided'] == true) continue;
    final currency = '${cobro['currency'] ?? ''}'.trim();
    if (currency.isEmpty || data.currencies[currency] == null) continue;
    final amount = moneyCents(
      cobro['amount'] ??
          (moneyCents(cobro['principal_amount']) +
              moneyCents(cobro['interest_amount'])),
    );
    if (amount <= 0) continue;
    final date = _dashboardDate(
      cobro['payment_date'] ?? cobro['collection_date'] ?? cobro['date'],
    );
    final desc = cobro['description']?.toString().trim() ?? '';
    final partLabel = desc.isEmpty ? 'Cobro de préstamo' : desc;

    event(
      DashboardEvent(
        'receivable:${cobro['id']}',
        date,
        partLabel,
        'Cobro por cobrar',
        currency,
        amount,
        1,
        DashboardTarget.transactions,
        cobro['id']?.toString(),
        null,
      ),
    );
  }

  final cardBalances = <String, Map<String, int?>>{
    for (final card in cards)
      card['id'].toString(): {
        for (final currency in cardCurrencies)
          currency: cardOpening(card, currency),
      },
  };

  const cardLabels = {
    'purchase': 'Compra con tarjeta',
    'interest': 'Intereses de tarjeta',
    'fee': 'Comisión de tarjeta',
    'payment': 'Pago de tarjeta',
    'refund': 'Devolución de tarjeta',
    'adjustment': 'Ajuste de tarjeta',
  };

  for (final tx in cardTransactions) {
    final id = tx['credit_card_id'].toString();
    final currency = tx['currency'].toString();
    final card = cardMap[id];

    if (card == null || !cardCurrencies.contains(currency)) {
      throw StateError('Movimiento de tarjeta no válido.');
    }

    final type = '${tx['transaction_type'] ?? ''}'.trim().toLowerCase();
    final effect = cardEffects[type];
    final amount = moneyCents(tx['amount']);
    final current = cardBalances[id]![currency];

    cardBalances[id]![currency] = effect == null || current == null
        ? null
        : current + effect * amount;

    final date = _dashboardDate(tx['transaction_date']);

    final category = expenseReportCategoryKey({
      ...tx,
      'source': 'credit_card',
      'card_transaction_type': type,
    });
    expense(cardSpendingCents(tx), date, currency, category);

    final description = tx['description']?.toString().trim() ?? '';
    final label = cardLabels[type] ?? type;
    final cardLabel = agendaCardLabel(card, includeName: false);

    event(
      DashboardEvent(
        'card:${tx['id']}',
        date,
        type == 'payment' || description.isEmpty ? label : description,
        '$label · $cardLabel',
        currency,
        amount,
        type == 'refund'
            ? 1
            : effect == null
            ? 0
            : -1,
        DashboardTarget.cards,
        id,
        category,
      ),
    );
  }

  for (final card in cards) {
    final values = cardBalances[card['id'].toString()]!;

    for (final currency in cardCurrencies) {
      final total = metric(currency);
      final balance = values[currency];

      if (balance == null) {
        total.cardKnown = false;
        continue;
      }

      if (balance > 0) {
        total.cardDebt += balance;
      }

      if (balance < 0) {
        total.cardCredit -= balance;
      }
    }

    if (card['is_active'] == true) {
      final total = metric(card['currency'].toString());
      final available = cardAvailable(card, cardUsed(card, cardTransactions));
      final previousAvailable = total.cardAvailable;

      total.cardAvailable = previousAvailable == null || available == null
          ? null
          : previousAvailable + available;
    }
  }

  final principalPaid = <String, int>{};

  for (final payment in debtPayments) {
    final id = payment['debt_id'].toString();
    final currency = payment['currency'].toString();
    final debt = debtMap[id];

    if (debt == null || debt['currency'] != currency) {
      throw StateError('Un abono tiene moneda diferente a su deuda.');
    }

    principalPaid[id] =
        (principalPaid[id] ?? 0) + moneyCents(payment['principal_amount']);

    final date = _dashboardDate(payment['payment_date']);

    expense(
      moneyCents(payment['interest_amount']) +
          moneyCents(payment['fee_amount']),
      date,
      currency,
      'debt_costs',
    );

    event(
      DashboardEvent(
        'debt:${payment['id']}',
        date,
        'Abono de deuda',
        '${debt['description']}'
            '${payment['account_id'] == null ? ' · Registro manual' : ''}',
        currency,
        debtPaymentTotalCents(payment),
        payment['account_id'] == null ? 0 : -1,
        DashboardTarget.debts,
        id,
        'debt_costs',
      ),
    );
  }

  for (final debt in debts) {
    if (['cancelled', 'paid'].contains(debt['status'])) {
      continue;
    }

    final pending =
        moneyCents(debt['original_amount']) -
        (principalPaid[debt['id'].toString()] ?? 0);

    if (pending < 0) {
      throw StateError('Hay una deuda con abonos superiores a su capital.');
    }

    final total = metric(debt['currency'].toString());
    total.loans += pending;

    final due = DateTime.tryParse('${debt['due_date']}');

    if (pending == 0 ||
        due == null ||
        !['active', 'overdue'].contains(debt['status'])) {
      continue;
    }

    final day = DateTime(due.year, due.month, due.day);

    if (day.isBefore(today)) {
      total.overdue += pending;
      total.overdueCount++;
    }

    if (day == today) {
      total.dueToday += pending;
      total.todayCount++;
    }
  }

  for (final budget in rows[3]) {
    final start = budgetStart(budget), end = budgetEnd(budget);
    if (end.isBefore(period.start) || start.isAfter(period.end)) {
      continue;
    }

    final total = metric(budget['currency'].toString());
    final limit = moneyCents(budget['budget_amount']);
    final spent = monthlyExpenses['${budget['id']}'] ?? 0;

    if (spent > limit) {
      total.exceededBudgets++;
    }

    data.budgets.add({
      ...budget,
      'name':
          '${data.categoryNames[budget['category_id'].toString()] ?? 'Categoría no disponible'} · ${isoDay(start)} a ${isoDay(end)}',
      'limit_cents': limit,
      'spent_cents': spent,
    });
  }

  data.financialFlows = dashboardFinancialFlows(data);
  for (final payment in receivablePayments) {
    if (payment['is_voided'] == true) continue;
    final date = _dashboardDate(
      payment['payment_date'] ?? payment['collection_date'] ?? payment['date'],
    );
    final cents = payment['amount'] == null
        ? moneyCents(payment['principal_amount']) +
              moneyCents(payment['interest_amount'])
        : moneyCents(payment['amount']);
    if (cents <= 0 || (!period.contains(date) && !previous.contains(date)))
      continue;
    data.financialFlows.add(
      DashboardFinancialFlow(
        eventId: 'receivable:${payment['id']}',
        date: date,
        currency: '${payment['currency']}',
        cents: cents,
        kind: 'income',
      ),
    );
  }
  final eventTitles = {for (final e in data.events) e.id: e.title};
  for (final flow in data.financialFlows) {
    final total = metric(flow.currency);
    final currentPeriod = period.contains(flow.date);
    if (flow.kind == 'income') {
      if (currentPeriod) {
        total.income += flow.cents;
        if (flow.accountMovement) total.accountIncome += flow.cents;
        addPart(
          'income',
          eventTitles[flow.eventId] ?? 'Ingreso',
          flow.cents,
          flow.currency,
        );
      } else {
        total.previousIncome += flow.cents;
      }
    } else if (currentPeriod) {
      total.expense += flow.cents;
      if (flow.accountMovement) total.accountExpense += flow.cents;
      final key = flow.categoryId ?? 'none';
      total.categories[key] = (total.categories[key] ?? 0) + flow.cents;
      addPart(
        'expense',
        data.categoryNames[key] ?? 'Sin categoría',
        flow.cents,
        flow.currency,
      );
    } else {
      total.previousExpense += flow.cents;
    }
  }

  data.accounts.sort(
    (a, b) => (b['balance_cents'] as int).compareTo(a['balance_cents'] as int),
  );

  data.events.sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });

  return data;
}
