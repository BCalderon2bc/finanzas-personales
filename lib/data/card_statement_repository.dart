import '../core/supabase_client.dart';
import 'card_statement_logic.dart';
export 'card_statement_logic.dart';

Future<List<Map<String, dynamic>>> statementRows(
  String table,
  String columns,
  String userId, {
  String? cardId,
  List<String>? transactionTypes,
  DateTime? from,
  DateTime? until,
  String dateColumn = 'transaction_date',
}) async {
  final rows = <Map<String, dynamic>>[];
  final order = table == 'credit_card_statement_payments' ? 'payment_id' : 'id';
  for (var offset = 0; ; offset += 500) {
    var query = supabase.from(table).select(columns).eq('user_id', userId);
    if (cardId != null) query = query.eq('credit_card_id', cardId);
    if (transactionTypes != null) {
      query = query.inFilter('transaction_type', transactionTypes);
    }
    if (from != null)
      query = query.gte(dateColumn, from.toUtc().toIso8601String());
    if (until != null)
      query = query.lt(dateColumn, until.toUtc().toIso8601String());
    final result = await query.order(order).range(offset, offset + 499);
    final page = List<Map<String, dynamic>>.from(result);
    rows.addAll(page);
    if (page.length < 500) {
      break;
    }
  }
  return rows;
}

Future<CardStatementData> loadCardStatements(String userId) async {
  final rows = await Future.wait([
    statementRows(
      'credit_card_statements',
      'id,user_id,credit_card_id,currency,closing_date,bonus_payment_date,due_date,statement_group_id,balance_due,minimum_due,overdue_due,charges_interest_due,intra_financing_due,bonifiable_interest_due,bonifiable_interest_status,notes,is_archived,is_voided',
      userId,
    ),
    statementRows(
      'credit_card_statement_payments',
      'payment_id,statement_id,user_id',
      userId,
    ),
    statementRows(
      'credit_card_transactions',
      'id,credit_card_id,transaction_type,amount,currency,transaction_date,reference,description,is_voided',
      userId,
      transactionTypes: const ['payment', 'refund'],
    ),
    statementRows('credit_card_statement_credits', '*', userId),
  ]);
  if (supabase.auth.currentUser?.id != userId) {
    throw StateError('La sesión cambió. Actualiza la pantalla.');
  }
  return CardStatementData(
    statements: rows[0],
    links: rows[1],
    payments: rows[2],
    credits: rows[3],
  );
}

/// Inicio y tarjetas: cortes vigentes y reservas bonificables aún pendientes.
/// El historial conserva su carga explícita por separado.
Future<CardStatementData> loadCurrentCardStatements(String userId) async {
  if (supabase.auth.currentUser?.id != userId)
    throw StateError('La sesión cambió.');
  final raw = Map<String, dynamic>.from(
    await supabase.rpc('app_current_card_statements_v1') as Map,
  );
  if (supabase.auth.currentUser?.id != userId)
    throw StateError('La sesión cambió.');
  List<Map<String, dynamic>> rows(String key) => [
    for (final r in raw[key] as List) Map<String, dynamic>.from(r as Map),
  ];
  return CardStatementData(
    statements: rows('statements'),
    links: rows('links'),
    payments: rows('payments'),
    credits: rows('credits'),
  );
}
