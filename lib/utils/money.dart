/// Historical API name retained; values now use millionths, not cents.
const int moneyScale = 1000000;
const int maxExactMoneyUnits = 9007199254740991;

int moneyCents(dynamic value) {
  var text = '$value'.trim().replaceAll(',', '.');
  if (text.contains(RegExp(r'[eE]'))) {
    final n = num.tryParse(text);
    if (n == null || !n.isFinite)
      throw FormatException('Monto inválido: $value');
    final fixed = n.toStringAsFixed(6);
    if (num.tryParse(fixed) != n) {
      throw FormatException('Usa hasta seis decimales: $value');
    }
    text = fixed;
  }
  if (!RegExp(r'^-?\d+(\.\d{1,6})?$').hasMatch(text)) {
    throw FormatException('Monto inválido; usa hasta seis decimales: $value');
  }
  final negative = text.startsWith('-');
  final parts = (negative ? text.substring(1) : text).split('.');
  final whole = BigInt.parse(parts[0]);
  final fraction = BigInt.parse(
    parts.length == 1 ? '0' : parts[1].padRight(6, '0'),
  );
  final units = whole * BigInt.from(moneyScale) + fraction;
  if (units > BigInt.from(maxExactMoneyUnits)) {
    throw FormatException('El monto excede el rango de precisión admitido.');
  }
  return (negative ? -units : units).toInt();
}

/// Decimal sin redondeo de presentación para enviar importes exactos a PostgreSQL.
String moneyDecimal(int units) {
  final value = BigInt.from(units);
  if (value.abs() > BigInt.from(maxExactMoneyUnits)) {
    throw const FormatException(
      'El monto excede el rango de precisión admitido.',
    );
  }
  final absolute = value.abs(), scale = BigInt.from(moneyScale);
  return '${value.isNegative ? '-' : ''}${absolute ~/ scale}.${(absolute % scale).toString().padLeft(6, '0')}';
}

Map<String, int> calculateBalances(
  List<Map<String, dynamic>> accounts,
  List<Map<String, dynamic>> transactions, {
  List<Map<String, dynamic>> cardPayments = const [],
  List<Map<String, dynamic>> debtPayments = const [],
}) {
  final balances = <String, int>{
    for (final a in accounts)
      a['id'].toString(): moneyCents(a['opening_balance']),
  };
  for (final tx in transactions) {
    if (tx['is_voided'] == true) continue;
    final type = tx['transaction_type'];
    // El esquema no indica la dirección de un ajuste; no inventar su efecto.
    if (type == 'adjustment') {
      throw StateError(
        'Hay ajustes registrados. Debemos definir su efecto antes de calcular el saldo.',
      );
    }
    final origin = tx['account_id'].toString();
    final destination = tx['destination_account_id']?.toString();
    final amount = moneyCents(tx['amount']);
    if (balances.containsKey(origin)) {
      switch (type) {
        case 'income':
        case 'deposit':
          balances[origin] = balances[origin]! + amount;
          break;
        case 'expense':
        case 'withdrawal':
        case 'transfer':
          balances[origin] = balances[origin]! - amount;
          break;
        default:
          throw StateError('Tipo de movimiento desconocido: $type');
      }
    }
    if (type == 'transfer' && balances.containsKey(destination)) {
      balances[destination!] =
          balances[destination]! +
          moneyCents(tx['destination_amount'] ?? tx['amount']);
    }
  }
  final currencies = {
    for (final account in accounts)
      account['id'].toString(): account['currency'],
  };
  for (final payment in cardPayments) {
    if (payment['is_voided'] == true) continue;
    final accountId = payment['account_id']?.toString();
    if (!balances.containsKey(accountId)) continue;
    if (currencies[accountId] !=
        (payment['account_debit_currency'] ?? payment['currency'])) {
      throw StateError(
        'La moneda del débito del pago no coincide con su cuenta.',
      );
    }
    balances[accountId!] =
        balances[accountId]! -
        moneyCents(payment['account_debit_amount'] ?? payment['amount']);
  }
  for (final payment in debtPayments) {
    if (payment['is_voided'] == true) continue;
    final accountId = payment['account_id']?.toString();
    if (!balances.containsKey(accountId)) continue;
    if (currencies[accountId] != payment['currency']) {
      throw StateError(
        'Un abono de deuda tiene una moneda diferente a su cuenta.',
      );
    }
    balances[accountId!] =
        balances[accountId]! - debtPaymentTotalCents(payment);
  }
  return balances;
}

// Contrato de BD: fee_amount YA incluye insurance_amount. No sumarlo otra vez.
int debtPaymentTotalCents(Map<String, dynamic> payment) =>
    moneyCents(payment['principal_amount']) +
    moneyCents(payment['interest_amount']) +
    moneyCents(payment['fee_amount']);

// Redondeo hacia arriba para importes pagables y aportes sugeridos.
// La presentación general usa displayUnitsRounded.
// Los cálculos y valores guardados conservan sus seis decimales.
int totalUnitsRounded(int units) {
  const unitsPerCent = moneyScale ~/ 100;
  final absolute = BigInt.from(units).abs();
  final cent = BigInt.from(unitsPerCent);
  final rounded = ((absolute + cent - BigInt.one) ~/ cent) * cent;
  return (units < 0 ? -rounded : rounded).toInt();
}

/// Redondeo solo para presentación, común a pantallas y archivos exportados.
/// Nunca usarlo para persistir importes o calcular un pago exigible.
int displayUnitsRounded(int units) {
  final cent = BigInt.from(moneyScale ~/ 100);
  final absolute = BigInt.from(units).abs();
  // Empates de medio centavo se alejan de cero, sin pasar por double.
  final rounded = ((absolute + cent ~/ BigInt.two) ~/ cent) * cent;
  return (units < 0 ? -rounded : rounded).toInt();
}

String formatAmountCents(int units) {
  final rounded = BigInt.from(displayUnitsRounded(units));
  final absolute = rounded.abs();
  final whole = (absolute ~/ BigInt.from(moneyScale))
      .toString()
      .replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (match) => '${match[1]},',
      );
  final decimals =
      ((absolute % BigInt.from(moneyScale)) ~/ BigInt.from(moneyScale ~/ 100))
          .toString()
          .padLeft(2, '0');
  return '${rounded.isNegative ? '-' : ''}$whole.$decimals';
}

/// Nombre conservado por compatibilidad. Todos los importes visibles usan 2 decimales.
String formatRecordAmountCents(int units) => formatAmountCents(units);

String formatMoneyCents(int? cents, String currency) {
  if (cents == null) {
    return 'Por revisar';
  }

  final symbol = currency == 'USD' ? '\$' : 'C\$';
  return '$symbol${formatAmountCents(cents)}';
}

// Presentación uniforme; la precisión original se conserva en los datos.
String formatRecordMoneyCents(int? cents, String currency) {
  if (cents == null) return 'Por revisar';
  final symbol = currency == 'USD' ? r'$' : r'C$';
  return '$symbol${formatRecordAmountCents(cents)}';
}

/// Saldos y sus colores usan el mismo redondeo que el resto de la pantalla.
/// No usar este valor para cálculos, cobros o conciliación.
int balanceDisplayUnits(int units) => displayUnitsRounded(units);

String formatBalanceMoneyCents(int? units, String currency) => formatMoneyCents(
  units == null ? null : balanceDisplayUnits(units),
  currency,
);
