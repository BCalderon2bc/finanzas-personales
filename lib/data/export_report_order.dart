import 'export_report_models.dart';

enum ExportDateOrder { newestFirst, oldestFirst }

String exportOrderLabel(ExportDateOrder order) => switch (order) {
  ExportDateOrder.newestFirst => 'Más recientes primero',
  ExportDateOrder.oldestFirst => 'Más antiguos primero',
};

DateTime? _date(Object? cell) {
  if (cell is ReportDateCell) return cell.date;
  if (cell is DateTime) return cell;
  if (cell is! String) return null;
  final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(cell.trim());
  if (match != null) {
    final day = int.parse(match[1]!),
        month = int.parse(match[2]!),
        year = int.parse(match[3]!);
    final date = DateTime(year, month, day);
    return date.year == year && date.month == month && date.day == day
        ? date
        : null;
  }
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}(T|$)').hasMatch(cell)) return null;
  return DateTime.tryParse(cell);
}

/// Orden de presentación después de calcular saldos. No altera datos de origen,
/// acumulados por fila, agrupaciones sin fecha ni pies de tabla.
ExportReport orderExportReport(
  ExportReport report, {
  ExportDateOrder order = ExportDateOrder.newestFirst,
}) {
  final tables = <ReportTable>[];
  for (final table in report.tables) {
    final column = table.columns.indexWhere(
      (name) => name.trim().toLowerCase() == 'fecha',
    );
    final due = table.columns.indexWhere(
      (name) => name.trim().toLowerCase() == 'vencimiento',
    );
    final index = column >= 0 ? column : due;
    if (index < 0) {
      tables.add(table);
      continue;
    }
    final indexed = table.rows.indexed.toList();
    indexed.sort((a, b) {
      final ac = index < a.$2.length ? a.$2[index] : null;
      final bc = index < b.$2.length ? b.$2[index] : null;
      final ad = _date(ac), bd = _date(bc);
      // Las fechas faltantes quedan al final en ambos sentidos.
      if (ad == null || bd == null) {
        if (ad == null && bd == null) return a.$1.compareTo(b.$1);
        return ad == null ? 1 : -1;
      }
      var cmp = ad.compareTo(bd);
      if (cmp == 0 &&
          ac is ReportDateCell &&
          bc is ReportDateCell &&
          ac.recordedAt != null &&
          bc.recordedAt != null) {
        cmp = ac.recordedAt!.compareTo(bc.recordedAt!);
      }
      if (cmp == 0) return a.$1.compareTo(b.$1);
      return order == ExportDateOrder.newestFirst ? -cmp : cmp;
    });
    tables.add(
      ReportTable(table.name, table.columns, [
        for (final entry in indexed) entry.$2,
      ], footerRows: table.footerRows),
    );
  }
  return report.copyWithTables(
    tables,
    notes: [
      for (final note in report.notes)
        if (!note.startsWith('Orden del detalle:')) note,
      'Orden del detalle: ${exportOrderLabel(order)}. Se ordena por fecha del movimiento; las cuotas y deudas, por vencimiento. Las tablas sin fecha conservan su agrupación. Los saldos por fila corresponden al saldo después de cada operación, calculado cronológicamente.',
    ],
  );
}
