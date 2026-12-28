import '../../data/financial_rules.dart';
import '../tools/tools_logic.dart' show categoryParts;
import '../../data/card_spending.dart';
import '../../data/payment_agenda_labels.dart' show agendaCardLabel;
import '../../data/expense_report_categories.dart';
import '../../data/exchange_rate.dart';
import '../../data/movement_exchange_rate.dart';
import '../../utils/card_cash_advance.dart';
import 'dashboard_models.dart';

/// Aporte financiero de un registro, separado de su efecto sobre saldos/deuda.
class DashboardFinancialFlow {
  const DashboardFinancialFlow({
    required this.eventId,
    required this.date,
    required this.currency,
    required this.cents,
    required this.kind,
    this.categoryId,
    this.rate,
    this.accountMovement = false,
    this.label,
  });
  final String eventId, currency, kind;
  final DateTime date;
  final int cents;
  final String? categoryId, label;
  final ExchangeRate? rate;
  final bool accountMovement;

  int converted(String target, ExchangeRate appRate) =>
      (rate ?? appRate).convert(cents, currency, target);
}

List<DashboardFinancialFlow> dashboardFinancialFlows(DashboardOverview data) {
  final result = <DashboardFinancialFlow>[];
  void add(
    Map<String, dynamic> row,
    String id,
    String kind,
    int cents,
    dynamic rawDate, {
    String? category,
    bool account = false,
    String? label,
  }) {
    if (cents == 0 || row['is_voided'] == true || row['_summary'] == true)
      return;
    final date = DateTime.tryParse('$rawDate')?.toLocal();
    if (date == null ||
        (!data.period.contains(date) && !data.period.previous.contains(date)))
      return;
    result.add(
      DashboardFinancialFlow(
        eventId: id,
        date: date,
        currency: '${row['currency']}',
        cents: cents,
        kind: kind,
        categoryId: category,
        rate: movementExchangeRate(row),
        accountMovement: account,
        label: label,
      ),
    );
  }

  for (final row in data.transactions.expand(categoryParts)) {
    final type = '${row['transaction_type']}'.trim().toLowerCase();
    final effect = financialEffect(row, 'account');
    final amount = effect.income;
    if (amount > 0) {
      add(
        row,
        'account:${row['id']}',
        'income',
        amount,
        row['transaction_date'],
        account: type == 'income',
      );
    }
    if (type == 'expense') {
      add(
        row,
        'account:${row['id']}',
        'expense',
        effect.expense,
        row['transaction_date'],
        category: row['category_id']?.toString() ?? 'none',
        account: true,
      );
    }
  }
  for (final row in data.creditCardTransactions) {
    add(
      row,
      'card:${row['id']}',
      'expense',
      financialEffect(row, 'card').expense,
      row['transaction_date'],
      category: expenseReportCategoryKey({
        ...row,
        'source': 'credit_card',
        'card_transaction_type': row['transaction_type'],
      }),
      label: isCardCashAdvance(row) ? cardCashAdvanceFeeLabel : null,
    );
  }
  for (final row in data.debtPayments) {
    add(
      row,
      'debt:${row['id']}',
      'expense',
      financialEffect(row, 'debt').expense,
      row['payment_date'],
      category: 'debt_costs',
      label: 'Intereses y cargos de deuda',
    );
  }
  return result;
}

/// Los detalles usan exactamente los aportes del resumen en su moneda original.
/// La actividad reciente conserva los eventos originales, sin esta proyección.
List<DashboardEvent> dashboardFinancialEvents(
  DashboardOverview data,
  String kind, {
  String? targetCurrency,
  ExchangeRate? appRate,
}) {
  final events = {for (final event in data.events) event.id: event};
  final result = <DashboardEvent>[];
  for (final flow in data.financialFlows) {
    if (!data.period.contains(flow.date) ||
        (kind != 'net' && flow.kind != kind) ||
        (targetCurrency != null &&
            flow.currency != targetCurrency &&
            data.presentationRate == null))
      continue;
    final event = events[flow.eventId];
    if (event == null) continue;
    final direction = flow.kind == 'income' ? 1 : -1;
    result.add(
      DashboardEvent(
        event.id,
        event.date,
        flow.label ?? event.title,
        event.detail,
        flow.currency,
        flow.cents.abs(),
        flow.cents.isNegative ? -direction : direction,
        event.target,
        event.entityId,
        flow.categoryId,
      ),
    );
  }
  result.sort((a, b) => b.date.compareTo(a.date));
  return result;
}

/// Detalle de la dona: mismos registros, importe de gasto y filtro de conversión.
List<DashboardEvent> dashboardCardExpenseEvents({
  required Iterable<Map<String, dynamic>> movements,
  required Iterable<Map<String, dynamic>> cards,
  required String currency,
  ExchangeRate? appRate,
  DashboardPeriod? period,
}) {
  final labels = {
    for (final card in cards)
      '${card['id']}': agendaCardLabel(card, includeName: false),
  };
  final result = <DashboardEvent>[];
  for (final row in movements) {
    final amount = cardSpendingCents(row);
    final date = DateTime.tryParse('${row['transaction_date']}')?.toLocal();
    final from = '${row['currency']}';
    if (amount == 0 ||
        date == null ||
        (period != null && !period.contains(date)) ||
        (from != currency &&
            movementExchangeRate(row) == null &&
            appRate == null))
      continue;
    final type = '${row['transaction_type']}';
    final label = isCardCashAdvance(row)
        ? cardCashAdvanceFeeLabel
        : switch (type) {
            'refund' => 'Devolución de tarjeta',
            'interest' => 'Intereses de tarjeta',
            'fee' => 'Comisión de tarjeta',
            _ => 'Compra con tarjeta',
          };
    final description = '${row['description'] ?? ''}'.trim();
    final cardId = '${row['credit_card_id']}';
    result.add(
      DashboardEvent(
        'card:${row['id']}',
        date,
        description.isEmpty ? label : '$label · $description',
        labels[cardId] ?? 'Tarjeta',
        from,
        amount.abs(),
        amount < 0 ? 1 : -1,
        DashboardTarget.cards,
        cardId,
        expenseReportCategoryKey({
          ...row,
          'source': 'credit_card',
          'card_transaction_type': type,
        }),
      ),
    );
  }
  result.sort((a, b) => b.date.compareTo(a.date));
  return result;
}
