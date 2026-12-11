
import '../core/supabase_client.dart';
import 'card_export_reports.dart';
import 'credit_card_additional_repository.dart';
import 'transaction_repository.dart';
import 'card_statement_repository.dart' show statementRows;
import 'debt_installment_repository.dart';
import 'export_report_models.dart';

Future<ExportReport> loadExportReport({
  required String kind,
  IncomeExpenseSelection selection = IncomeExpenseSelection.both,
  String? cardId,
  String? additionalCardFilter,
  String? accountId,
  required String currency,
  required DateTime start,
  required DateTime end,
  required DateTime month,
}) async {
  final uid = supabase.auth.currentUser?.id;

  if (uid == null) {
    throw StateError('Debes iniciar sesión.');
  }

  if (!['all', 'NIO', 'USD'].contains(currency) ||
      ![
        'movements',
        'consolidated_expenses',
        'debts',
        'budgets',
        'credit_cards',
        'credit_card_expenses',
        'accounts',
        'debit_cards',
      ].contains(kind)) {
    throw ArgumentError('Tipo de reporte o moneda inválidos.');
  }

  final effectiveSelection =
  (kind == 'movements' || kind == 'accounts')
      ? selection
      : IncomeExpenseSelection.both;

  final effectiveCardId =
  (kind == 'credit_cards' ||
      kind == 'credit_card_expenses' ||
      kind == 'debit_cards')
      ? cardId
      : null;

  final effectiveAdditionalFilter =
  kind == 'credit_card_expenses' ? additionalCardFilter : null;

  final effectiveAccountId = kind == 'accounts' ? accountId : null;

  // Reporte de gastos de tarjetas de crédito.
  if (kind == 'credit_card_expenses') {
    final values = await Future.wait<List<Map<String, dynamic>>>([
      statementRows(
        'credit_cards',
        '*,financial_institutions(name)',
        uid,
      ),
      statementRows(
        'credit_card_transactions',
        '*,credit_card_additionals(holder_name,last_four)',
        uid,
      ),
      if (effectiveCardId != null &&
          effectiveAdditionalFilter?.isNotEmpty == true)
        loadAdditionalCards(effectiveCardId, uid),
    ]);

    if (supabase.auth.currentUser?.id != uid) {
      throw StateError('La sesión cambió.');
    }

    final additionalCards =
    values.length == 3 ? values[2] : <Map<String, dynamic>>[];

    return creditCardExpensesExport(
      cards: values[0],
      movements: values[1],
      start: start,
      end: end,
      generatedAt: DateTime.now(),
      currency: currency,
      cardId: effectiveCardId,
      additionalCardFilter: effectiveAdditionalFilter,
      additionalCard: additionalCards
          .where(
            (card) =>
        card['id']?.toString() == effectiveAdditionalFilter,
      )
          .firstOrNull,
    );
  }

  // Reportes de tarjetas, cuentas y tarjetas de débito.
  if (['credit_cards', 'debit_cards', 'accounts'].contains(kind)) {
    final credit = kind == 'credit_cards';

    final values = await Future.wait<List<Map<String, dynamic>>>([
      statementRows(
        credit ? 'credit_cards' : 'debit_cards',
        kind == 'accounts'
            ? '*'
            : '*,financial_institutions(name)',
        uid,
      ),
      statementRows(
        'accounts',
        kind == 'debit_cards'
            ? 'id,name,currency,opening_balance,financial_institutions(name)'
            : 'id,name,currency,opening_balance',
        uid,
      ),
      loadUserTransactions(uid),
      statementRows(
        'credit_card_transactions',
        credit
            ? '*,credit_card_additionals(holder_name,last_four)'
            : '*',
        uid,
      ),
      statementRows(
        'debt_payments',
        '*',
        uid,
      ),
    ]);

    if (supabase.auth.currentUser?.id != uid) {
      throw StateError('La sesión cambió.');
    }

    if (credit) {
      return creditCardsExport(
        cards: values[0],
        movements: values[3],
        start: start,
        end: end,
        generatedAt: DateTime.now(),
        currency: currency,
        cardId: effectiveCardId,
      );
    }

    return debitCardsExport(
      cards: values[0],
      accounts: values[1],
      transactions: values[2],
      cardPayments: values[3]
          .where((p) => p['transaction_type'] == 'payment')
          .toList(),
      debtPayments: values[4],
      start: start,
      end: end,
      generatedAt: DateTime.now(),
      currency: currency,
      cardId: effectiveCardId,
      accountId: effectiveAccountId,
      allAccounts: kind == 'accounts',
      selection: effectiveSelection,
    );
  }

  // Reporte de deudas.
  if (kind == 'debts') {
    final values = await Future.wait<Object>([
      statementRows(
        'debts',
        'id,description,creditor_name,currency,original_amount,status,due_date',
        uid,
      ),
      loadDebtInstallments(uid),
    ]);

    if (supabase.auth.currentUser?.id != uid) {
      throw StateError('La sesión cambió.');
    }

    final debts = values[0] as List<Map<String, dynamic>>;
    final data = values[1] as DebtInstallmentData;

    return debtsReport(
      debts: debts,
      payments: data.payments,
      installments: data,
      currency: currency,
      generatedAt: DateTime.now(),
    );
  }

  // Reportes de movimientos, gastos consolidados y presupuestos.
  final data = await loadIncomeExpenseData(
    includeBudgets: kind == 'budgets',
    userId: uid,
  );

  if (supabase.auth.currentUser?.id != uid) {
    throw StateError('La sesión cambió.');
  }

  if (kind == 'consolidated_expenses') {
    return consolidatedExpensesReport(
      data.movements,
      start,
      end,
      currency,
      DateTime.now(),
    );
  }

  if (kind == 'movements') {
    return movementsReport(
      data.movements,
      start,
      end,
      currency,
      DateTime.now(),
      selection: effectiveSelection,
    );
  }

  return budgetsReport(
    budgets: data.budgets,
    categories: data.categories,
    movements: data.movements,
    month: month,
    currency: currency,
    generatedAt: DateTime.now(),
  );
}

Future<
    ({
    List<ExportMovement> movements,
    List<Map<String, dynamic>> categories,
    List<Map<String, dynamic>> budgets,
    })>
loadIncomeExpenseData({
  bool includeBudgets = false,
  String? userId,
}) async {
  final uid = userId ?? supabase.auth.currentUser?.id;

  if (uid == null || supabase.auth.currentUser?.id != uid) {
    throw StateError('Debes iniciar sesión.');
  }

  final values = await Future.wait<List<Map<String, dynamic>>>([
    loadUserTransactions(uid),
    statementRows(
      'accounts',
      'id,name,currency',
      uid,
    ),
    statementRows(
      'categories',
      'id,name',
      uid,
    ),
    statementRows(
      'credit_cards',
      'id,name,currency',
      uid,
    ),
    statementRows(
      'credit_card_transactions',
      'id,credit_card_id,account_id,category_id,transaction_type,charge_kind,cash_advance_fee,amount,currency,transaction_date,description,reference,is_voided,is_receivable_funding,account_debit_amount,account_debit_currency,payment_exchange_rate',
      uid,
    ),
    statementRows(
      'debts',
      'id,description,currency',
      uid,
    ),
    statementRows(
      'debt_payments',
      'id,debt_id,account_id,principal_amount,interest_amount,fee_amount,insurance_amount,currency,payment_date,reference,is_voided',
      uid,
    ),
    if (includeBudgets)
      statementRows(
        'budgets',
        'id,category_id,currency,budget_amount,month,start_date,end_date',
        uid,
      ),
  ]);

  if (supabase.auth.currentUser?.id != uid) {
    throw StateError('La sesión cambió.');
  }

  final normalized = normalizeExportMovements(
    accountMovements: values[0],
    accounts: values[1],
    categories: values[2],
    cards: values[3],
    cardMovements: values[4],
    debts: values[5],
    debtPayments: values[6],
  );

  return (
  movements: normalized,
  categories: values[2],
  budgets: includeBudgets
      ? values[7]
      : <Map<String, dynamic>>[],
  );
}
