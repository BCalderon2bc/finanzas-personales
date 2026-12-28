const attachmentSources = {
  'transactions': 'Cuentas y efectivo',
  'app_fx_transfers': 'Cambios de moneda',
  'credit_card_transactions': 'Movimientos de tarjetas',
  'credit_card_statements': 'Estados de cuenta',
  'credit_card_holds': 'Flotantes de tarjetas',
  'card_zero_installment_charges': 'Cuotas tasa cero',
  'debt_payments': 'Pagos de deudas',
  'receivable_loans': 'Préstamos por cobrar',
  'receivable_loan_payments': 'Cobros de préstamos',
  'person_entries': 'Movimientos con personas',
  'person_notes': 'Notas de personas',
};
String attachmentSize(dynamic value) {
  final n = num.tryParse('$value');
  if (n == null || !n.isFinite || n < 0) return 'Tamaño no disponible';
  if (n < 1024) return '${n.toInt()} B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  if (n < 1024 * 1024 * 1024)
    return '${(n / (1024 * 1024)).toStringAsFixed(2)} MB';
  return '${(n / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String attachmentDate(dynamic value) {
  final d = DateTime.tryParse('$value')?.toLocal();
  if (d == null) return 'Fecha no disponible';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

bool validAttachmentPath(String bucket, String path) =>
    ['movement-receipts', 'person-receipts'].contains(bucket) &&
    path.split('/').length == 3 &&
    path.split('/').every((p) => p.isNotEmpty && p != '..' && p != '.') &&
    !path.contains('\\');
