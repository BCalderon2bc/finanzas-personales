import '../../data/export_report_models.dart';
import '../../utils/money.dart';

typedef ReviewRow = Map<String, dynamic>;
List<ReviewRow> reviewRows(dynamic value) => [
  for (final row in value as List? ?? []) Map<String, dynamic>.from(row as Map),
];
String reviewStamp(dynamic value) {
  final d = DateTime.tryParse('$value')?.toLocal();
  if (d == null) return 'Fecha no disponible';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

String reviewMonth(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-01';
List<String> reviewWarnings(ReviewRow review, int localPending) {
  final accounts = reviewRows(review['accounts']);
  return [
    if (localPending > 0)
      '$localPending operaciones pendientes de sincronizar en este dispositivo.',
    if (accounts.any((a) => a['is_active'] == true && a['reconciled'] != true))
      'Hay cuentas activas sin conciliación coincidente al último día del mes.',
    if (accounts.any((a) => (a['invalid'] as num? ?? 0) > 0))
      'Hay movimientos con tipo o moneda incompatible.',
    if ((review['uncategorized'] as num? ?? 0) > 0)
      '${review['uncategorized']} movimientos sin categoría.',
    if (reviewRows(
      review['financial'],
    ).any((r) => (r['missing_rate'] as num? ?? 0) > 0))
      'Hay conversiones sin tasa; los importes convertidos son parciales.',
  ];
}

ExportReport closureReport(ReviewRow closure) {
  final s = Map<String, dynamic>.from(closure['snapshot'] as Map);
  return ExportReport(
    title: 'Cierre mensual · versión ${closure['revision']}',
    period: '${closure['month']}',
    generatedAt: DateTime.parse('${closure['created_at']}'),
    tables: [
      ReportTable(
        'Cuentas al cierre',
        const [
          'Cuenta',
          'Moneda',
          'Saldo al inicio',
          'Entradas',
          'Salidas',
          'Saldo al final',
          'Conciliada',
        ],
        [
          for (final a in reviewRows(s['accounts']))
            [
              '${a['name']}',
              '${a['currency']}',
              MoneyCell(moneyCents(a['start_balance'])),
              MoneyCell(moneyCents(a['incoming'])),
              MoneyCell(moneyCents(a['outgoing'])),
              MoneyCell(moneyCents(a['end_balance'])),
              a['reconciled'] == true ? 'Sí' : 'Por revisar',
            ],
        ],
      ),
    ],
    totals: [
      for (final r in reviewRows(s['financial'])) ...[
        ReportTotal(
          '${r['currency']}',
          'Ingreso financiero equivalente',
          moneyCents(r['income']),
        ),
        ReportTotal(
          '${r['currency']}',
          'Gasto neto equivalente',
          moneyCents(r['expense']),
        ),
        ReportTotal(
          '${r['currency']}',
          'Resultado equivalente',
          moneyCents(r['income']) - moneyCents(r['expense']),
        ),
      ],
    ],
    notes: [
      'Fotografía guardada: cambios posteriores no modifican este cierre. Los equivalentes USD y NIO representan los mismos movimientos; no deben sumarse entre sí.',
      'Las entradas y salidas incluyen pagos y transferencias; no son ingresos y gastos financieros. Importes exactos conservados con presentación a dos decimales.',
      'Tasa general al capturar: ${s['app_rate'] ?? 'sin configurar'} C\$/USD. Se prioriza la tasa propia de cada operación. Zona: UTC ${s['offset_minutes']} minutos.',
      for (final r in reviewRows(s['rate_basis']))
        'Tasa usada para aportes ${r['currency']}: ${r['rate'] ?? 'sin tasa'} C\$/USD · ${r['source'] == 'movement' ? 'propia del movimiento' : 'general'} · ${r['contributions']} aportes.',
      ...reviewWarnings(s, 0),
      '${closure['notes'] ?? ''}',
    ],
  );
}

const auditTables = <String, String>{
  'accounts': 'Cuentas y efectivo',
  'credit_cards': 'Tarjetas',
  'debts': 'Préstamos por pagar',
  'transactions': 'Movimientos',
  'app_fx_transfers': 'Cambios de moneda',
  'credit_card_transactions': 'Movimientos de tarjeta',
  'debt_payments': 'Abonos de préstamos',
  'receivable_loans': 'Préstamos por cobrar',
  'receivable_loan_payments': 'Cobros de préstamos',
  'person_account_entries': 'Cuentas con personas',
};
const auditFields = <String, String>{
  'name': 'Nombre',
  'description': 'Descripción',
  'transaction_type': 'Tipo',
  'kind': 'Tipo',
  'direction': 'Sentido',
  'amount': 'Importe',
  'amount_nio': 'Equivalente NIO',
  'currency': 'Moneda',
  'exchange_rate': 'Tasa',
  'payment_exchange_rate': 'Tasa del pago',
  'conversion_rate': 'Tasa de conversión',
  'principal_amount': 'Capital',
  'interest_amount': 'Intereses',
  'fee_amount': 'Cargos',
  'insurance_amount': 'Seguro',
  'applied_principal_amount': 'Capital aplicado',
  'account_amount': 'Importe en cuenta',
  'account_debit_amount': 'Débito de cuenta',
  'account_debit_currency': 'Moneda del débito',
  'cash_advance_fee': 'Comisión de retiro',
  'cash_advance_account_id': 'Cuenta del retiro',
  'destination_amount': 'Importe destino',
  'destination_currency': 'Moneda destino',
  'opening_balance': 'Saldo inicial',
  'opening_balance_usd': 'Saldo inicial USD',
  'opening_balance_nio': 'Saldo inicial NIO',
  'original_amount': 'Capital original',
  'credit_limit': 'Límite',
  'limit_exchange_rate': 'Tasa del límite',
  'status': 'Estado',
  'is_active': 'Activa',
  'is_voided': 'Anulado',
  'void_reason': 'Motivo de anulación',
  'transaction_date': 'Fecha',
  'payment_date': 'Fecha del pago',
  'loan_date': 'Fecha del préstamo',
  'entry_date': 'Fecha',
  'due_date': 'Vencimiento',
  'account_id': 'Cuenta',
  'destination_account_id': 'Cuenta destino',
  'category_id': 'Categoría',
  'credit_card_id': 'Tarjeta',
  'debt_id': 'Préstamo',
  'loan_id': 'Préstamo por cobrar',
  'person_account_id': 'Cuenta con persona',
  'charge_kind': 'Clase de cargo',
  'is_receivable_funding': 'Financia préstamo',
};
List<String> changedAuditFields(ReviewRow row) {
  final a = Map<String, dynamic>.from(row['before_data'] as Map? ?? {}),
      b = Map<String, dynamic>.from(row['after_data'] as Map? ?? {});
  return {...a.keys, ...b.keys}.where((k) => a[k] != b[k]).toList()..sort();
}
