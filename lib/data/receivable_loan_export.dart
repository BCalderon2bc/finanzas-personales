import 'export_report_models.dart';
import 'receivable_loan_logic.dart';
import '../utils/money.dart';

String receivableReportDate(Object? value) {
  final d = DateTime.tryParse('$value')?.toLocal();
  return d == null
      ? 'Sin fecha'
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

ExportReport receivableLoanExport(
  Map<String, dynamic> loan,
  Iterable<Map<String, dynamic>> payments,
  DateTime now,
) {
  final currency = '${loan['currency']}';
  final own =
      payments
          .where(
            (p) =>
                '${p['loan_id']}' == '${loan['id']}' && p['is_voided'] != true,
          )
          .toList()
        ..sort((a, b) {
          final date = '${a['payment_date']}'.compareTo('${b['payment_date']}');
          return date != 0
              ? date
              : '${a['created_at']}'.compareTo('${b['created_at']}');
        });
  final original = moneyCents(loan['principal_amount']);
  final paid = receivablePrincipalPaid(
    '${loan['id']}',
    own,
    loanCurrency: currency,
  );
  final pending = receivablePending(loan, own);
  final voided = loan['is_voided'] == true;
  return ExportReport(
    title: voided
        ? 'Estado de cuenta - Registro anulado'
        : 'Estado de cuenta por cobrar',
    scopeLabel: 'Deudor: ${loan['borrower_name']}',
    period:
        'Fecha del préstamo: ${receivableReportDate(loan['loan_date'])} · Emitido: ${receivableReportDate(now.toIso8601String())}',
    generatedAt: now,
    totals: [
      ReportTotal(currency, 'Capital original', original),
      ReportTotal(currency, 'Capital abonado', paid),
      if (!voided) ReportTotal(currency, 'Capital pendiente', pending),
    ],
    tables: [
      ReportTable(
        'Detalle de cobros',
        [
          'Fecha',
          'Moneda del cobro',
          'Capital recibido',
          'Intereses recibidos',
          'Aplicado a capital ($currency)',
          'Referencia',
        ],
        [
          for (final p in own)
            [
              receivableReportDate(p['payment_date']),
              '${p['currency'] ?? currency}',
              MoneyCell(moneyCents(p['principal_amount'])),
              MoneyCell(moneyCents(p['interest_amount'] ?? 0)),
              MoneyCell(receivablePaymentAppliedPrincipalCents(p, currency)),
              '${p['reference'] ?? ''}',
            ],
        ],
      ),
    ],
    notes: [
      if ('${loan['description'] ?? ''}'.trim().isNotEmpty)
        'Concepto: ${loan['description']}',
      if (loan['due_date'] != null)
        'Vencimiento: ${receivableReportDate(loan['due_date'])}',
      voided
          ? 'Registro anulado. Este documento no constituye un saldo exigible.'
          : pending == 0
          ? 'Estado: capital saldado.'
          : 'Estado: capital pendiente.',
      'El saldo corresponde al capital. Los intereses cobrados se detallan por separado y no reducen el capital.',
      if (own.isEmpty) 'No hay cobros vigentes registrados.',
      'Solo incluye cobros vigentes de este préstamo. Los cobros anulados están excluidos.',
    ],
  );
}
