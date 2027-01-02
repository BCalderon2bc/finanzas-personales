import '../../utils/money.dart';

DateTime accountMonthStart(DateTime date) => DateTime(date.year, date.month);
DateTime accountMonthEnd(DateTime date) =>
    DateTime(date.year, date.month + 1, 0);
String accountMonthLabel(DateTime date) {
  const months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];
  return '${months[date.month - 1]} ${date.year}';
}

class AccountMovementEffect {
  const AccountMovementEffect(this.units, this.currency);
  final int units;
  final String currency;
}

/// Native impact on the selected account. Incoming FX transfers use the
/// amount actually received, not the amount debited from the source account.
AccountMovementEffect? accountMovementEffect(
  Map<String, dynamic> row,
  String accountId,
  String currency,
) {
  if (row['is_voided'] == true) return null;
  final type = row['transaction_type'];
  final origin = '${row['account_id']}' == accountId;
  final destination =
      type == 'transfer' && '${row['destination_account_id']}' == accountId;
  if (!origin && !destination) return null;
  if (![
    'income',
    'deposit',
    'expense',
    'withdrawal',
    'transfer',
    'card_payment',
    'debt_payment',
  ].contains(type))
    return null;
  var total = BigInt.zero;
  if (origin) {
    if (row['currency'] != currency)
      throw StateError('La moneda del movimiento no coincide con la cuenta.');
    final amount = BigInt.from(moneyCents(row['amount']));
    total += ['income', 'deposit'].contains(type) ? amount : -amount;
  }
  if (destination) {
    if ((row['destination_currency'] ?? row['currency']) != currency) {
      throw StateError('La moneda recibida no coincide con la cuenta.');
    }
    total += BigInt.from(
      moneyCents(row['destination_amount'] ?? row['amount']),
    );
  }
  if (total.abs() > BigInt.from(maxExactMoneyUnits))
    throw StateError('El importe supera el rango de precisión.');
  return AccountMovementEffect(total.toInt(), currency);
}

String accountMovementKey(Map<String, dynamic> row) =>
    '${row['source']}:${row['id']}';

int accountMonthNet(int incoming, int outgoing) {
  final value = BigInt.from(incoming) - BigInt.from(outgoing);
  if (value.abs() > BigInt.from(maxExactMoneyUnits)) {
    throw StateError('El total supera el rango de precisión.');
  }
  return value.toInt();
}

bool sameAccountMonthCursor(Map<String, dynamic> a, Map<String, dynamic> b) =>
    a.length == b.length &&
    a.keys.every((key) => b.containsKey(key) && a[key] == b[key]);
