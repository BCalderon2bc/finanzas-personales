import '../../data/exchange_rate.dart';
import '../../utils/money.dart';

/// Solo para resúmenes visibles: parte del mismo saldo a dos decimales que
/// Cuentas y efectivo. Evita amplificar residuos invisibles al cambiar moneda.
/// No usar para guardar movimientos, pagar ni conciliar saldos exactos.
int dashboardAccountBalance(
  int exactUnits,
  String from,
  String to,
  ExchangeRate rate,
) => balanceDisplayUnits(
  rate.convert(balanceDisplayUnits(exactUnits), from, to),
);
