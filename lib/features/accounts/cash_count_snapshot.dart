import '../../utils/money.dart';
import 'cash_count_logic.dart';

/// Valida la foto guardada con sus propias denominaciones, incluso si se archivaron.
class CashCountSnapshot {
  CashCountSnapshot(
    Map<String, dynamic> row,
    String accountId,
    String currency,
  ) {
    if (row['account_id'] != accountId || row['currency'] != currency) {
      throw const FormatException('El conteo no corresponde a esta cuenta.');
    }
    final raw = row['counts'];
    if (raw is! List) throw const FormatException('Desglose no válido.');
    final catalog = parseCashDenominations(currency, raw);
    totals = CashCountTotals(
      currency,
      cashInputFromSaved(currency, raw),
      catalog: catalog,
    );
    if (totals.total != moneyCents(row['counted'])) {
      throw const FormatException(
        'El total guardado no coincide con el desglose.',
      );
    }
    final value = '${row['day']}';
    final parsed = DateTime.tryParse(value);
    if (parsed == null || cashDay(parsed) != value) {
      throw const FormatException('Fecha del conteo no válida.');
    }
    day = parsed;
  }
  late final CashCountTotals totals;
  late final DateTime day;
}
