import '../../utils/money.dart';

enum CashKind { note, coin }

class CashDenomination {
  const CashDenomination(this.kind, this.minor, {this.active = true});
  final CashKind kind;
  final int minor;
  final bool active;
  String get id => '${kind.name}:$minor';
  int get units => minor * (moneyScale ~/ 100);
}

void checkCashCurrency(String currency) {
  if (!['USD', 'NIO'].contains(currency))
    throw const FormatException('Moneda no admitida.');
}

List<CashDenomination> parseCashDenominations(
  String currency,
  List<dynamic> rows,
) {
  checkCashCurrency(currency);
  final ids = <String>{}, result = <CashDenomination>[];
  if (rows.length > 500)
    throw const FormatException('El catálogo supera el máximo permitido.');
  for (final raw in rows) {
    final r = Map<String, dynamic>.from(raw as Map),
        kind = '${raw['kind']}',
        minor = int.tryParse('${raw['minor']}');
    if (!['note', 'coin'].contains(kind) ||
        minor == null ||
        minor < 1 ||
        minor > 100000000)
      throw const FormatException('Denominación no válida.');
    final d = CashDenomination(
      kind == 'note' ? CashKind.note : CashKind.coin,
      minor,
      active: r['active'] != false,
    );
    if (!ids.add(d.id))
      throw const FormatException('Una denominación está repetida.');
    result.add(d);
  }
  result.sort((a, b) {
    final kind = a.kind.index.compareTo(b.kind.index);
    return kind == 0 ? b.minor.compareTo(a.minor) : kind;
  });
  return result;
}

int? cashQuantity(String text) {
  if (text.trim().isEmpty) return 0;
  if (!RegExp(r'^\d{1,7}$').hasMatch(text)) return null;
  final n = int.tryParse(text);
  return n != null && n <= 1000000 ? n : null;
}

int? cashSafeSubtotal(CashDenomination d, int q) {
  const max = 1000000000 * moneyScale;
  if (q < 0 || q > 1000000 || d.minor <= 0 || d.minor > 100000000) return null;
  if (q != 0 && d.units > max ~/ q) return null;
  return d.units * q;
}

class CashCountTotals {
  CashCountTotals(
    String currency,
    Map<String, String> input, {
    required List<CashDenomination> catalog,
  }) {
    checkCashCurrency(currency);
    if (input.keys.any((key) => !catalog.any((d) => d.id == key)))
      throw const FormatException('Denominación no válida.');
    final ids = <String>{};
    for (final d in catalog) {
      if (!ids.add(d.id)) throw const FormatException('Denominación repetida.');
      final q = cashQuantity(input[d.id] ?? '');
      if (q == null)
        throw const FormatException(
          'Usa cantidades enteras entre 0 y 1,000,000.',
        );
      final value = cashSafeSubtotal(d, q);
      if (value == null || total > 1000000000 * moneyScale - value)
        throw const FormatException(
          'El total supera el máximo de 1,000,000,000.',
        );
      if (d.kind == CashKind.note) {
        notes += value;
        notePieces += q;
      } else {
        coins += value;
        coinPieces += q;
      }
      if (q > 0)
        counts.add({'kind': d.kind.name, 'minor': d.minor, 'quantity': q});
    }
    if (counts.length > 80)
      throw const FormatException(
        'Un conteo admite hasta 80 denominaciones con cantidad.',
      );
  }
  int notes = 0, coins = 0, notePieces = 0, coinPieces = 0;
  int get total => notes + coins;
  int get pieces => notePieces + coinPieces;
  final List<Map<String, dynamic>> counts = [];
}

String cashDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
Map<String, String> cashInputFromSaved(String currency, List<dynamic> saved) {
  final catalog = parseCashDenominations(currency, saved),
      out = <String, String>{};
  for (final raw in saved) {
    final r = Map<String, dynamic>.from(raw as Map),
        id = '${raw['kind']}:${raw['minor']}';
    if (cashQuantity('${r['quantity']}') == null)
      throw const FormatException('No se pudo validar ese desglose.');
    out[id] = '${r['quantity']}';
  }
  CashCountTotals(currency, out, catalog: catalog);
  return out;
}

int? cashDenominationMinor(String text) {
  if (!RegExp(
    r'^\d{1,7}(\.\d{1,2})?$',
  ).hasMatch(text.trim().replaceAll(',', '.')))
    return null;
  try {
    final units = moneyCents(text.trim().replaceAll(',', '.'));
    if (units < 10000 || units > 1000000 * moneyScale || units % 10000 != 0)
      return null;
    return units ~/ 10000;
  } catch (_) {
    return null;
  }
}

/// Conserva solo valores activos y cantidades ya contadas/copiadas; nunca cambia un valor histórico.
List<CashDenomination> cashCountingCatalog(
  List<CashDenomination> configured, {
  List<CashDenomination> previous = const [],
  Map<String, String> quantities = const {},
  List<CashDenomination> copied = const [],
}) {
  final selected = {for (final d in configured.where((d) => d.active)) d.id: d};
  for (final old in previous) {
    final text = quantities[old.id] ?? '';
    if (text.isNotEmpty && cashQuantity(text) != 0)
      selected.putIfAbsent(
        old.id,
        () => CashDenomination(old.kind, old.minor, active: false),
      );
  }
  for (final old in copied)
    selected.putIfAbsent(
      old.id,
      () => CashDenomination(old.kind, old.minor, active: false),
    );
  return selected.values.toList()..sort((a, b) {
    final k = a.kind.index.compareTo(b.kind.index);
    return k == 0 ? b.minor.compareTo(a.minor) : k;
  });
}
