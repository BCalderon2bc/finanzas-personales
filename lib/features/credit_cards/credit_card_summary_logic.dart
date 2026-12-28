import '../../utils/money.dart';
import 'credit_card_balances.dart';

class CardCurrencySummary {
  const CardCurrencySummary({
    required this.currency,
    required this.opening,
    required this.charges,
    required this.payments,
    required this.credits,
    required this.reserved,
    required this.pending,
    required this.processed,
    required this.registered,
  });
  final String currency;
  final int opening,
      charges,
      payments,
      credits,
      reserved,
      pending,
      processed,
      registered;
}

class CardSummaryData {
  const CardSummaryData(this.currencies, this.limit, this.used, this.available);
  final List<CardCurrencySummary> currencies;
  final int limit;
  final int? used, available;
}

/// Reutiliza las filas agrupadas que ya carga la pantalla; no descarga historial.
CardSummaryData buildCardSummary(
  Map<String, dynamic> card,
  Iterable<Map<String, dynamic>> movements,
) {
  if (!cardCurrencies.contains(card['currency'])) {
    throw StateError('Revisa la moneda de esta tarjeta.');
  }
  final rows = movements
      .where(
        (row) =>
            '${row['credit_card_id']}' == '${card['id']}' &&
            row['is_voided'] != true,
      )
      .toList();
  for (final row in rows) {
    if (!cardCurrencies.contains(row['currency']) ||
        !{
          ...cardEffects.keys,
          'pending_purchase',
          'bonifiable_interest',
        }.contains(row['transaction_type'])) {
      throw StateError(
        'Hay movimientos con tipo o moneda sin definir. Revisa el historial de esta tarjeta.',
      );
    }
    if (moneyCents(row['amount']) < 0) {
      throw StateError(
        'Hay un movimiento con importe inválido. Revisa el historial.',
      );
    }
  }
  int total(String currency, Set<String> types) => rows
      .where(
        (row) =>
            row['currency'] == currency &&
            types.contains(row['transaction_type']),
      )
      .fold(0, (sum, row) => sum + moneyCents(row['amount']));
  final currencies = <CardCurrencySummary>[];
  for (final currency in ['USD', 'NIO']) {
    final processed = cardBalance(
      card,
      rows.where((row) => row['transaction_type'] != 'bonifiable_interest'),
      currency,
    );
    final registered = cardBalance(card, rows, currency);
    if (processed == null || registered == null) {
      throw StateError('No se pudo verificar el saldo de esta tarjeta.');
    }
    currencies.add(
      CardCurrencySummary(
        currency: currency,
        opening: cardOpening(card, currency),
        charges: total(currency, {'purchase', 'interest', 'fee'}),
        payments: total(currency, {'payment'}),
        credits: total(currency, {'refund'}),
        reserved: total(currency, {'bonifiable_interest'}),
        pending: total(currency, {'pending_purchase'}),
        processed: processed,
        registered: registered,
      ),
    );
  }
  final used = cardUsed(card, rows);
  return CardSummaryData(
    currencies,
    moneyCents(card['credit_limit']),
    used,
    cardAvailable(card, used),
  );
}

String exactCardSummaryMoney(int units, String currency) {
  final value = BigInt.from(units);
  final absolute = value.abs();
  final whole = (absolute ~/ BigInt.from(moneyScale))
      .toString()
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  final decimals = (absolute % BigInt.from(moneyScale)).toString().padLeft(
    6,
    '0',
  );
  return '${currency == 'USD' ? r'$' : r'C$'}${units < 0 ? '-' : ''}$whole.$decimals';
}
