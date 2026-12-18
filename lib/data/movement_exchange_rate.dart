import 'exchange_rate.dart';

/// Todas las tasas guardadas representan córdobas por un dólar.
/// Una tasa de tarjeta/límite no sustituye a la tasa propia del movimiento.
ExchangeRate? movementExchangeRate(Map<String, dynamic> movement) {
  for (final key in ['exchange_rate', 'payment_exchange_rate', 'conversion_rate']) {
    final rate = ExchangeRate.tryParse('${movement[key] ?? ''}');
    if (rate != null) return rate;
  }
  return null;
}
