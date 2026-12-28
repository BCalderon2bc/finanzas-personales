import '../../data/card_statement_logic.dart';
import '../../data/exchange_rate.dart';
import '../../utils/money.dart';

enum CardSheetOrder { bank, highest, lowest, due }

enum CardSheetAmount { total, minimum }

typedef CardPaymentRow = ({
  Map<String, dynamic> card,
  List<StatementProgress> cuts,
});

String sheetBank(Map<String, dynamic> card) {
  final bank = card['financial_institutions'];
  final name = bank is Map ? '${bank['name'] ?? ''}'.trim() : '';
  return name.isEmpty ? 'Sin banco' : name;
}

String _normalized(String value) {
  var result = value.trim().toLowerCase();
  const accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  accents.forEach((from, to) => result = result.replaceAll(from, to));
  return result;
}

int _byBank(CardPaymentRow a, CardPaymentRow b) {
  for (final pair in [
    (sheetBank(a.card), sheetBank(b.card)),
    ('${a.card['card_reference'] ?? ''}', '${b.card['card_reference'] ?? ''}'),
    ('${a.card['name'] ?? ''}', '${b.card['name'] ?? ''}'),
    ('${a.card['id']}', '${b.card['id']}'),
  ]) {
    final comparison = _normalized(pair.$1).compareTo(_normalized(pair.$2));
    if (comparison != 0) return comparison;
  }
  return 0;
}

/// Valor de comparación, no monto que se registra al pagar.
/// Sin tasa o con un corte incompleto se devuelve null, nunca un total parcial.
int? sheetPaymentAmount(
  CardPaymentRow row,
  String currency,
  ExchangeRate? rate,
  CardSheetAmount basis,
) {
  if (!{'USD', 'NIO'}.contains(currency)) return null;
  var total = BigInt.zero;
  for (final cut in row.cuts) {
    if (cut.settled) continue;
    final value = basis == CardSheetAmount.total
        ? cut.remaining
        : cut.minimumRemaining;
    final from = '${cut.statement['currency']}';
    if (!cut.known || value == null || !{'USD', 'NIO'}.contains(from))
      return null;
    if (from != currency && rate == null) return null;
    try {
      final converted = from == currency
          ? value
          : rate!.convert(value, from, currency);
      total += BigInt.from(converted);
      if (total.abs() > BigInt.from(maxExactMoneyUnits)) return null;
    } catch (_) {
      return null;
    }
  }
  return total.toInt();
}

int _due(CardPaymentRow row) => row.cuts.fold(8640000000000000, (first, cut) {
  final due = cut.settled ? null : statementDate(cut.statement['due_date']);
  final value = due?.millisecondsSinceEpoch;
  return value != null && value < first ? value : first;
});
List<CardPaymentRow> sortedCardPaymentRows(
  List<CardPaymentRow> rows, {
  CardSheetOrder order = CardSheetOrder.bank,
  String currency = 'USD',
  ExchangeRate? rate,
  CardSheetAmount basis = CardSheetAmount.total,
}) {
  final amounts =
      (order == CardSheetOrder.highest || order == CardSheetOrder.lowest)
      ? {
          for (final row in rows)
            '${row.card['id']}': sheetPaymentAmount(row, currency, rate, basis),
        }
      : <String, int?>{};
  return [...rows]..sort((a, b) {
    if (order == CardSheetOrder.due) {
      final difference = _due(a).compareTo(_due(b));
      if (difference != 0) return difference;
    } else if (order == CardSheetOrder.highest ||
        order == CardSheetOrder.lowest) {
      final av = amounts['${a.card['id']}'], bv = amounts['${b.card['id']}'];
      // Los desconocidos van al final en ambas direcciones.
      if (av == null && bv != null) return 1;
      if (av != null && bv == null) return -1;
      if (av != null && bv != null) {
        final difference = order == CardSheetOrder.highest
            ? bv.compareTo(av)
            : av.compareTo(bv);
        if (difference != 0) return difference;
      }
    }
    return _byBank(a, b);
  });
}
