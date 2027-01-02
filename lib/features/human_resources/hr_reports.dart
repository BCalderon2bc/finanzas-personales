import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:file_saver/file_saver.dart';
import '../../core/appearance.dart';
import '../../data/export_report_models.dart';
import '../../data/export_report_writer.dart';
import '../../utils/money.dart';
import 'hr_benefits.dart';

typedef HrReportRow = Map<String, dynamic>;
const _kinds = {
  'payroll': 'Nómina',
  'aguinaldo': 'Aguinaldo',
  'annuality': 'Anualidad',
  'settlement': 'Liquidación',
  'vacation': 'Vacaciones',
  'bonus': 'Bonificación',
};
const _states = {'draft': 'Borrador', 'paid': 'Pagado', 'void': 'Anulado'};

ExportReport hrReport({
  required String company,
  required String period,
  required List<HrReportRow> rows,
  required String Function(dynamic) employee,
  bool receipt = false,
}) {
  final tables = <ReportTable>[];
  final totals = <ReportTotal>[];
  // Separate currencies to avoid combining dollars and córdobas.
  for (final currency in ['NIO', 'USD']) {
    final filtered = rows.where((r) => r['currency'] == currency).toList();
    if (filtered.isEmpty) continue;
    final paid = filtered.where((r) => r['status'] == 'paid').toList();
    int sum(String field) =>
        paid.fold<int>(0, (s, r) => s + moneyCents(r[field] ?? 0));
    if (receipt) {
      final r = filtered.first;
      final lines = <List<Object?>>[
        ['Trabajador', employee(r['employee_id'])],
        ['Concepto', _kinds[r['kind']] ?? r['kind']],
        ['Período', '${r['period_start']} a ${r['period_end']}'],
        ['Fecha pagada', r['paid_on']],
        ['Estado', _states[r['status']] ?? r['status']],
        ['Moneda', currency],
        for (final e in const {
          'base_amount': 'Base',
          'overtime_amount': 'Horas extras',
          'holiday_amount': 'Recargo feriado',
          'additions': 'Otros ingresos',
          'gross_amount': 'Bruto',
          'inss_employee': 'INSS laboral',
          'ir_amount': 'IR',
          'deductions': 'Otras deducciones',
          'loan_deduction': 'Cuota de préstamo',
          'net_amount': 'Líquido pagado',
          'inss_employer': 'INSS patronal (estimado)',
          'inatec_amount': 'INATEC (estimado)',
        }.entries)
          [e.value, MoneyCell(moneyCents(r[e.key] ?? 0))],
        for (final d in hrBenefitDetails(r)) ...[
          [
            'Cuota ${_kinds[d['kind']]} (${d['period_start']} a ${d['period_end']})',
            MoneyCell(moneyCents(d['amount'] ?? 0)),
          ],
          if (hrBenefitNumber(d['advance']) > 0)
            [
              'Anticipo sobre programación',
              MoneyCell(moneyCents(d['advance'])),
            ],
        ],
        ['Referencia', 'RRHH:${r['id']}'],
        ['Observaciones', r['notes'] ?? ''],
      ];
      tables.add(
        ReportTable('Detalle del pago $currency', ['Concepto', 'Valor'], lines),
      );
    } else {
      tables.add(
        ReportTable(
          'Pagos $currency',
          [
            'Trabajador',
            'Período',
            'Concepto',
            'Estado',
            'Bruto',
            'INSS',
            'IR',
            'Otras ded.',
            'Préstamo',
            'Neto',
          ],
          [
            for (final r in filtered)
              [
                employee(r['employee_id']),
                '${r['period_start']} / ${r['period_end']}',
                _kinds[r['kind']] ?? r['kind'],
                _states[r['status']] ?? r['status'],
                for (final k in [
                  'gross_amount',
                  'inss_employee',
                  'ir_amount',
                  'deductions',
                  'loan_deduction',
                  'net_amount',
                ])
                  MoneyCell(moneyCents(r[k] ?? 0)),
              ],
          ],
        ),
      );
    }
    if (!receipt && filtered.any((r) => hrBenefitDetails(r).isNotEmpty))
      tables.add(
        ReportTable(
          'Cuotas incluidas en nómina $currency (ya incluidas en bruto y neto)',
          [
            'Trabajador',
            'Nómina',
            'Estado',
            'Prestación',
            'Período prestación',
            'Cuota',
            'Anticipo programado',
          ],
          [
            for (final r in filtered)
              for (final d in hrBenefitDetails(r))
                [
                  employee(r['employee_id']),
                  '${r['period_start']} / ${r['period_end']}',
                  _states[r['status']] ?? r['status'],
                  _kinds[d['kind']] ?? d['kind'],
                  '${d['period_start']} / ${d['period_end']}',
                  MoneyCell(moneyCents(d['amount'] ?? 0)),
                  MoneyCell(moneyCents(d['advance'] ?? 0)),
                ],
          ],
        ),
      );
    totals.addAll([
      ReportTotal(currency, 'Bruto pagado', sum('gross_amount')),
      ReportTotal(currency, 'Neto desembolsado', sum('net_amount')),
      ReportTotal(currency, 'INSS patronal estimado', sum('inss_employer')),
      ReportTotal(currency, 'INATEC estimado', sum('inatec_amount')),
      ReportTotal(
        currency,
        'Costo estimado (bruto + aportes)',
        sum('gross_amount') + sum('inss_employer') + sum('inatec_amount'),
      ),
    ]);
  }
  if (tables.isEmpty)
    tables.add(
      const ReportTable(
        'Sin registros',
        ['Detalle'],
        [
          ['No hay pagos en el período'],
        ],
      ),
    );
  return ExportReport(
    title: receipt ? 'Comprobante de pago RRHH' : 'Nómina y prestaciones',
    period: period,
    generatedAt: DateTime.now(),
    tables: tables,
    totals: totals,
    scopeLabel: company,
    notes: const [
      'Totales de registros pagados solamente; borradores y anulados no suman. Monedas separadas.',
      'Aportes patronales estimados, no representan una remesa realizada. Comprobante interno, no certificación oficial.',
    ],
  );
}

Future<Uint8List> hrReportBytes(ExportReport report, bool pdf) async {
  if (!pdf) return reportExcel(report);
  final appearance = AppearanceController.instance;
  return reportPdf(
    report,
    regularFont: await rootBundle.load(appearance.regularAsset),
    boldFont: await rootBundle.load(appearance.boldAsset),
  );
}

Future<String?> hrSaveReport(Uint8List bytes, String filename, bool pdf) async {
  final mime = pdf ? MimeType.pdf : MimeType.microsoftExcel;
  final ext = pdf ? 'pdf' : 'xlsx';
  final path = kIsWeb || defaultTargetPlatform == TargetPlatform.linux
      ? await FileSaver.instance.saveFile(
          name: filename,
          bytes: bytes,
          fileExtension: ext,
          mimeType: mime,
        )
      : await FileSaver.instance.saveAs(
          name: filename,
          bytes: bytes,
          fileExtension: ext,
          mimeType: mime,
        );
  if (path != null && (path.isEmpty || path.startsWith('Something went wrong')))
    throw StateError('No se pudo guardar el archivo.');
  return path;
}
