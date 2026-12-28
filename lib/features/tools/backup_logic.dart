import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'tools_logic.dart';

void validateZipSize(
  Uint8List bytes, {
  int maxBytes = 125 * 1024 * 1024,
  int maxFiles = 10000,
}) {
  final directory = ZipDirectory.read(InputStream(bytes));
  if (directory.fileHeaders.length > maxFiles)
    throw StateError('El archivo contiene demasiados elementos.');
  var size = 0;
  final names = <String>{};
  for (final h in directory.fileHeaders) {
    final n = h.filename;
    if (n.startsWith('/') ||
        n.contains('\\') ||
        n.split('/').contains('..') ||
        !names.add(n))
      throw StateError('Ruta inválida o repetida dentro del ZIP.');
    final length = h.uncompressedSize;
    if (length == null || length < 0) throw StateError('Tamaño inválido.');
    size += length;
    if (size > maxBytes)
      throw StateError('El contenido descomprimido supera el límite.');
  }
}

bool backupOwnFile(ToolRow data, Map file) {
  final bucket = file['bucket'], p = '${file['path']}'.split('/');
  if (p.length != 3 || p.any((s) => s.isEmpty || s == '..')) return false;
  final tables = data['tables'];
  if (tables is! Map) return false;
  if (bucket == 'movement-receipts')
    return (tables[p[0]] is List) &&
        (tables[p[0]] as List).any(
          (r) =>
              r['id'] == p[1] ||
              p[0] == 'credit_card_statements' &&
                  r['statement_group_id'] == p[1],
        );
  if (bucket == 'person-receipts') {
    final own = (tables['person_accounts'] as List? ?? []).any(
      (r) => r['id'] == p[0],
    );
    if (!own) return false;
    if (p[1].startsWith('note_'))
      return (tables['person_account_notes'] as List? ?? []).any(
        (r) => 'note_${r['id']}' == p[1] && r['person_account_id'] == p[0],
      );
    return (tables['person_account_entries'] as List? ?? []).any(
      (r) => r['id'] == p[1] && r['person_account_id'] == p[0],
    );
  }
  return false;
}

String backupTableName(String table) =>
    const {
      'accounts': 'Cuentas y efectivo',
      'categories': 'Categorías',
      'transactions': 'Movimientos de cuentas',
      'app_fx_transfers': 'Cambios de moneda',
      'credit_cards': 'Tarjetas de crédito',
      'credit_card_transactions': 'Movimientos de tarjetas',
      'credit_card_holds': 'Flotantes',
      'credit_card_statements': 'Cortes de tarjetas',
      'credit_card_statement_payments': 'Pagos asignados a cortes',
      'credit_card_statement_credits': 'Créditos de cortes',
      'credit_card_additionals': 'Tarjetas adicionales',
      'debit_cards': 'Tarjetas de débito',
      'debts': 'Préstamos por pagar',
      'debt_payments': 'Abonos de préstamos',
      'debt_installments': 'Cuotas de préstamos',
      'debt_installment_payments': 'Abonos asignados a cuotas',
      'receivable_loans': 'Préstamos por cobrar',
      'receivable_loan_payments': 'Cobros de préstamos',
      'person_accounts': 'Cuentas con personas',
      'person_account_entries': 'Movimientos con personas',
      'person_account_notes': 'Notas de personas',
      'person_account_closures': 'Cierres con personas',
      'person_entry_changes': 'Historial con personas',
      'personal_notes': 'Notas personales',
      'vehicles': 'Vehículos',
      'vehicle_expenses': 'Gastos de vehículos',
      'budgets': 'Presupuestos',
      'recurring_expenses': 'Servicios periódicos',
      'recurring_expense_payments': 'Pagos de servicios',
      'user_financial_settings': 'Tasa de cambio',
      'app_user_preferences': 'Preferencias personales',
      'app_account_reconciliations': 'Conciliaciones',
      'app_quick_templates': 'Plantillas de registro',
      'app_saving_goals': 'Metas de ahorro',
      'app_cash_plans': 'Previsiones de dinero',
      'app_finance_tools': 'Reglas, sobres, bienes y favoritos',
      'app_transaction_splits': 'Distribución por categorías',
      'app_posted_operations': 'Identificaciones de operaciones',
      'app_networth_snapshots': 'Capturas del patrimonio',
      'app_review_dismissals': 'Avisos de revisión descartados',
      'app_reminder_dismissals': 'Recordatorios descartados',
      'card_zero_plans': 'Planes tasa cero',
      'card_zero_installments': 'Cuotas tasa cero',
      'card_zero_allocations': 'Asignaciones tasa cero',
      'card_zero_installment_charges': 'Cargos tasa cero',
      'card_payment_edits': 'Historial de pagos de tarjeta',
      'card_zero_plan_edits': 'Historial de planes tasa cero',
      'recurring_expense_checks': 'Revisión de servicios',
      'recurring_expense_fixed_extras': 'Extras fijos de servicios',
      'recurring_expense_monthly_totals': 'Totales mensuales de servicios',
      'receivables': 'Cuentas por cobrar anteriores',
      'receivable_payments': 'Cobros anteriores',
      'recurring_transactions': 'Movimientos programados',
      'installment_plans': 'Planes de cuotas anteriores',
      'installments': 'Cuotas anteriores',
    }[table] ??
    'Otros datos financieros';
