import '../utils/money.dart';

typedef _Row = Map<String, dynamic>;

String receivableMoney(int cents, String currency) =>
    formatMoneyCents(cents, currency);

double? receivableRate(Object? raw) {
  if (raw == null) return null;
  final text = '$raw'.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  if (value == null || !value.isFinite || value <= 0) return null;
  return value;
}

/// Convierte [amountCents] desde [fromCurrency] hacia [toCurrency] usando [rate]
/// (córdobas por $ 1 USD). Si las monedas son iguales, devuelve [amountCents].
int? convertReceivableCents(
  int amountCents,
  String fromCurrency,
  String toCurrency,
  double? rate,
) {
  final from = fromCurrency.toUpperCase();
  final to = toCurrency.toUpperCase();
  if (from == to) return amountCents;
  if (rate == null || !rate.isFinite || rate <= 0) return null;
  final converted = from == 'NIO' && to == 'USD'
      ? amountCents / rate
      : from == 'USD' && to == 'NIO'
      ? amountCents * rate
      : null;
  if (converted == null || !converted.isFinite) return null;
  return converted.round();
}

/// Monto aplicado al capital del préstamo en la moneda del préstamo.
int receivablePaymentAppliedPrincipalCents(_Row payment, String loanCurrency) {
  final applied = payment['applied_principal_amount'];
  if (applied != null) {
    return moneyCents(applied);
  }
  final payCurrency = '${payment['currency'] ?? loanCurrency}';
  final principalCents = moneyCents(payment['principal_amount']);
  if (payCurrency == loanCurrency) return principalCents;
  final rate = receivableRate(payment['exchange_rate']);
  return convertReceivableCents(
        principalCents,
        payCurrency,
        loanCurrency,
        rate,
      ) ??
      principalCents;
}

int receivablePrincipalPaid(
  String loanId,
  Iterable<_Row> payments, {
  String? loanCurrency,
}) => payments
    .where((p) => p['loan_id'].toString() == loanId && p['is_voided'] != true)
    .fold<int>(
      0,
      (sum, p) =>
          sum +
          (loanCurrency == null
              ? moneyCents(
                  p['applied_principal_amount'] ?? p['principal_amount'],
                )
              : receivablePaymentAppliedPrincipalCents(p, loanCurrency)),
    );

int receivablePending(_Row loan, Iterable<_Row> payments) {
  final loanCurrency = loan['currency'].toString();
  final own = payments.where(
    (p) =>
        p['loan_id'].toString() == loan['id'].toString() &&
        p['is_voided'] != true,
  );
  final pending =
      moneyCents(loan['principal_amount']) -
      receivablePrincipalPaid(
        loan['id'].toString(),
        own,
        loanCurrency: loanCurrency,
      );
  if (pending < 0) {
    throw StateError('Los cobros superan el capital del préstamo.');
  }
  return pending;
}

bool receivableOverdue(_Row loan, int pending, DateTime now) {
  if (loan['is_voided'] == true || pending <= 0) {
    return false;
  }
  final due = DateTime.tryParse('${loan['due_date']}');
  if (due == null) {
    return false;
  }
  return DateTime(
    due.year,
    due.month,
    due.day,
  ).isBefore(DateTime(now.year, now.month, now.day));
}

// Filas derivadas en memoria: nunca se insertan en public.transactions.
List<_Row> receivableAccountMovements(List<_Row> loans, List<_Row> payments) {
  final result = <_Row>[];
  final activeLoans = {
    for (final l in loans.where((l) => l['is_voided'] != true))
      l['id'].toString(): l,
  };
  _Row row({
    required String id,
    required String loanId,
    required String accountId,
    required String type,
    required dynamic amount,
    required String currency,
    required dynamic date,
    dynamic createdAt,
    required String description,
    dynamic reference,
  }) => {
    'id': id,
    'account_id': accountId,
    'destination_account_id': null,
    'category_id': null,
    'transaction_type': type,
    'amount': amount,
    'currency': currency,
    'transaction_date': date,
    'created_at': createdAt,
    'description': description,
    'reference': reference,
    'is_reconciled': false,
    'source': 'receivable_loan',
    'loan_id': loanId,
  };
  for (final loan in activeLoans.values) {
    receivablePending(loan, payments);
    if (loan['is_historical'] == true ||
        loan['is_sale_receivable'] == true ||
        loan['credit_card_id'] != null ||
        loan['account_id'] == null) {
      continue;
    }
    result.add(
      row(
          id: 'receivable:loan:${loan['id']}',
          loanId: loan['id'].toString(),
          accountId: loan['account_id'].toString(),
          type: 'withdrawal',
          amount: loan['principal_amount'],
          currency: loan['currency'].toString(),
          date: loan['loan_date'],
          createdAt: loan['created_at'],
          description: 'Dinero prestado a ${loan['borrower_name']}',
          reference: loan['reference'],
        )
        ..['principal_amount'] = loan['principal_amount']
        ..['exchange_rate'] = loan['exchange_rate'],
    );
  }
  for (final payment in payments.where((p) => p['is_voided'] != true)) {
    final loan = activeLoans[payment['loan_id'].toString()];
    if (loan == null) {
      throw StateError('Hay un cobro vigente sin préstamo vigente.');
    }
    final loanCurrency = loan['currency'].toString();
    final payCurrency = '${payment['currency'] ?? loanCurrency}';
    final rate = receivableRate(
      payment['exchange_rate'] ?? loan['exchange_rate'],
    );
    for (final component in ['principal_amount', 'interest_amount']) {
      if (moneyCents(payment[component]) == 0) {
        continue;
      }
      final capital = component == 'principal_amount';
      final rawCents = moneyCents(payment[component]);
      // RPC: principal/interés y account_amount ya están en la moneda recibida.
      // account_amount es el TOTAL bancario, no el capital: no sumar el interés dos veces.
      final accountTotal = payment['account_amount'] == null
          ? moneyCents(payment['principal_amount']) +
                moneyCents(payment['interest_amount'])
          : moneyCents(payment['account_amount']);
      final accountCents = capital
          ? accountTotal - moneyCents(payment['interest_amount'])
          : rawCents;
      if (accountCents <= 0) continue;
      result.add(
        row(
            id: 'receivable:payment:${payment['id']}:$component',
            loanId: loan['id'].toString(),
            accountId: payment['account_id'].toString(),
            type: capital ? 'deposit' : 'income',
            amount: accountCents / moneyScale,
            currency: payCurrency,
            date: payment['payment_date'],
            createdAt: payment['created_at'],
            description:
                '${capital ? 'Capital devuelto por' : 'Intereses cobrados a'} ${loan['borrower_name']}',
            reference: payment['reference'],
          )
          ..['exchange_rate'] = rate
          ..['principal_amount'] = payment['principal_amount']
          ..['interest_amount'] = payment['interest_amount']
          ..['payment_total'] =
              (moneyCents(payment['principal_amount']) +
                  moneyCents(payment['interest_amount'])) /
              moneyScale,
      );
    }
  }
  return result;
}
