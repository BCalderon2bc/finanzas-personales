import '../core/supabase_client.dart';
import 'receivable_loan_logic.dart';

typedef _Row = Map<String, dynamic>;

class ReceivableLoanData {
  const ReceivableLoanData(this.loans, this.payments);
  final List<_Row> loans, payments;
}

Future<List<_Row>> _receivableRows(
    String table,
    String columns,
    String userId,
    ) async {
  final rows = <_Row>[];
  for (var offset = 0; ; offset += 500) {
    final result = await supabase
        .from(table)
        .select(columns)
        .eq('user_id', userId)
        .order('id')
        .range(offset, offset + 499);
    final page = List.of(result.map((e) => _Row.from(e)));
    rows.addAll(page);
    if (page.length < 500) {
      break;
    }
  }
  return rows;
}

Future<ReceivableLoanData> loadReceivableLoanData(String userId) async {
  final rows = await Future.wait([
    _receivableRows(
      'receivable_loans',
      'id, user_id, borrower_name, description, principal_amount, '
          'currency, exchange_rate, account_id, credit_card_id, '
          'card_transaction_id, is_historical, is_sale_receivable, '
          'loan_date, due_date, reference, created_at, is_voided, '
          'void_reason, voided_at',
      userId,
    ),
    _receivableRows(
      'receivable_loan_payments',
      'id, loan_id, account_id, principal_amount, applied_principal_amount, '
          'interest_amount, account_amount, currency, exchange_rate, '
          'payment_date, reference, created_at, is_voided, void_reason, '
          'voided_at',
      userId,
    ),
  ]);
  return ReceivableLoanData(rows[0], rows[1]);
}

Future<List<_Row>> loadReceivableAccountMovements(
    String userId,
    ) async {
  final data = await loadReceivableLoanData(userId);
  return receivableAccountMovements(data.loans, data.payments);
}