import 'dashboard_account_balance.dart';
import '../../data/exchange_rate.dart';
import '../../data/movement_exchange_rate.dart';
import 'dashboard_models.dart';

/// Crea una vista equivalente. Nunca modifica los registros ni el original.
DashboardOverview convertDashboard(
  DashboardOverview source,
  String target,
  ExchangeRate rate,
) {
  final result = DashboardOverview(
    source.month,
    period: source.period,
    loadedAt: source.loadedAt,
  );
  final total = result.currencies[target];
  if (total == null) {
    throw ArgumentError('Moneda de presentación inválida.');
  }
  result.presentationRate = rate;
  result.financialFlows = source.financialFlows;
  result.rateNote = source.rateNote;
  result.transactions = source.transactions;
  result.debts = source.debts;
  result.categoryNames.addAll(source.categoryNames);
  result.categoryStyles.addAll(source.categoryStyles);
  result.cardSpending = source.cardSpending;
  result.creditCards = source.creditCards;
  result.creditCardTransactions = source.creditCardTransactions;
  result.debtPayments = source.debtPayments;

  for (final entry in source.currencies.entries) {
    final c = entry.value;
    int convert(int value) => rate.convert(value, entry.key, target);
    // El saldo visible se calcula por cuenta abajo, igual que su detalle.
    total.loans += convert(c.loans);
    total.overdue += convert(c.overdue);
    total.dueToday += convert(c.dueToday);
    total.cardDebt += convert(c.cardDebt);
    total.cardCredit += convert(c.cardCredit);
    total.cardAvailable = total.cardAvailable == null || c.cardAvailable == null
        ? null
        : total.cardAvailable! + convert(c.cardAvailable!);
    total.cardKnown = total.cardKnown && c.cardKnown;
    total.overdueCount += c.overdueCount;
    total.todayCount += c.todayCount;
    total.activeAccounts += c.activeAccounts;
    total.exceededBudgets += c.exceededBudgets;
    total.movements += c.movements;
  }

  final eventTitles = {
    for (final event in source.events) event.id: event.title,
  };
  for (final flow in source.financialFlows) {
    final amount = flow.converted(target, rate);
    if (source.period.contains(flow.date)) {
      if (flow.kind == 'income') {
        total.income += amount;
        if (flow.accountMovement) total.accountIncome += amount;
      } else {
        total.expense += amount;
        if (flow.accountMovement) total.accountExpense += amount;
        final key = flow.categoryId ?? 'none';
        total.categories[key] = (total.categories[key] ?? 0) + amount;
      }
      (result.totalParts[flow.kind] ??= []).add((
        label: flow.kind == 'income'
            ? eventTitles[flow.eventId] ?? 'Ingreso'
            : source.categoryNames[flow.categoryId] ?? 'Sin categoría',
        cents: amount,
        currency: target,
      ));
    } else if (source.period.previous.contains(flow.date)) {
      if (flow.kind == 'income')
        total.previousIncome += amount;
      else
        total.previousExpense += amount;
    }
  }
  for (final entry in source.totalParts.entries) {
    if (entry.key == 'income' || entry.key == 'expense' || entry.key == 'cash')
      continue;
    result.totalParts[entry.key] = [
      for (final part in entry.value)
        (
          label: part.label,
          cents: rate.convert(part.cents, part.currency, target),
          currency: target,
        ),
    ];
  }

  for (final account in source.accounts) {
    final currency = account['currency'].toString();
    final exactBalance = account['balance_cents'] as int;
    final visibleBalance = dashboardAccountBalance(
      exactBalance,
      currency,
      target,
      rate,
    );
    result.accounts.add({
      ...account,
      'original_currency': currency,
      'original_balance_cents': exactBalance,
      'currency': target,
      'balance_cents': visibleBalance,
    });
    if (account['is_active'] == false) continue;
    total.cash += visibleBalance;
    if (visibleBalance != 0) {
      (result.totalParts['cash'] ??= []).add((
        label: account['name']?.toString().trim().isNotEmpty == true
            ? account['name'].toString().trim()
            : 'Cuenta',
        cents: visibleBalance,
        currency: target,
      ));
    }
  }
  for (final budget in source.budgets) {
    final currency = budget['currency'].toString();
    result.budgets.add({
      ...budget,
      'name': '${budget['name']} · $currency',
      'currency': target,
      'limit_cents': rate.convert(
        budget['limit_cents'] as int,
        currency,
        target,
      ),
      'spent_cents': rate.convert(
        budget['spent_cents'] as int,
        currency,
        target,
      ),
    });
  }
  // Los listados de detalle conservan los importes y monedas originales.
  result.events.addAll(source.events);
  result.accounts.sort(
    (a, b) => (b['balance_cents'] as int).compareTo(a['balance_cents'] as int),
  );
  return result;
}

/// Importe de la fila del resumen; nunca transforma el evento original.
int? dashboardEventAmount(
  DashboardOverview data,
  DashboardEvent event,
  String target,
) {
  final from = event.currency.isEmpty ? target : event.currency;
  if (from == target) return event.cents;
  Map<String, dynamic>? movement;
  final records = event.id.startsWith('account:')
      ? data.transactions
      : event.id.startsWith('card:')
      ? data.creditCardTransactions
      : event.id.startsWith('debt:')
      ? data.debtPayments
      : const <Map<String, dynamic>>[];
  final id = event.id.substring(event.id.indexOf(':') + 1);
  for (final record in records) {
    if ('${record['id']}' == id) {
      movement = record;
      break;
    }
  }
  final rate =
      (movement == null ? null : movementExchangeRate(movement)) ??
      data.presentationRate;
  if (rate == null) return null;
  return rate.convert(event.cents, from, target);
}

/// Mismos aportes y redondeo por registro que la cabecera del período.
Map<String, int> dashboardCategoryAmounts(
  DashboardOverview source,
  String target,
  ExchangeRate appRate,
) {
  final result = <String, int>{};
  for (final flow in source.financialFlows) {
    if (flow.kind != 'expense' || !source.period.contains(flow.date)) continue;
    final key = flow.categoryId ?? 'none';
    result[key] = (result[key] ?? 0) + flow.converted(target, appRate);
  }
  return result;
}
