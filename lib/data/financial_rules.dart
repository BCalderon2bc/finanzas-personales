import '../utils/money.dart';
import '../utils/card_cash_advance.dart';
import 'card_spending.dart';

/// Unidades exactas a seis decimales. Los pagos cambian saldos, no duplican gastos.
typedef FinancialEffect = ({int income, int expense});

FinancialEffect financialEffect(Map<String, dynamic> row, String source) {
  if (row['is_voided'] == true || row['_summary'] == true)
    return (income: 0, expense: 0);
  if (source == 'card') return (income: 0, expense: cardSpendingCents(row));
  if (source == 'debt')
    return (
      income: 0,
      expense:
          moneyCents(row['interest_amount'] ?? 0) +
          moneyCents(row['fee_amount'] ?? 0),
    );
  final type = '${row['transaction_type']}';
  final amount = moneyCents(row['amount'] ?? 0);
  final principalRecovered =
      type == 'deposit' && row['source'] == 'receivable_loan';
  final receivedFromCard = row['source'] == cashAdvanceDepositSource;
  return (
    income:
        !principalRecovered &&
            !receivedFromCard &&
            ['income', 'deposit'].contains(type)
        ? amount
        : 0,
    expense: type == 'expense' ? amount : 0,
  );
}

const financialRulesExplanation =
    'El gasto se reconoce en la compra o cargo. Pagar una tarjeta no vuelve a ser gasto. En préstamos por pagar, solo intereses y cargos son gasto financiero; el capital reduce la deuda. Recuperar capital prestado es una entrada de dinero, no un ingreso ganado. Las devoluciones de tarjeta reducen el gasto una sola vez. Las transferencias mueven dinero entre cuentas.';
const cashFlowExplanation =
    'Entradas y salidas explican el cambio del dinero en cuentas y efectivo. Incluyen transferencias, capital de préstamos y pagos de tarjetas. No equivalen a ingresos y gastos financieros.';
