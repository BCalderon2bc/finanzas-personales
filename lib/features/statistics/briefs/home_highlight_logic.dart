import '../../../data/card_statement_logic.dart';

const homeHighlightTitles = <String, String>{
  'priority': '¿Qué tarjeta debo pagar primero?',
  'purchases': 'Mis gastos más grandes',
  'incoming': 'Cuánto dinero está por entrar',
  'fixed': 'Mis gastos fijos están cambiando',
  'attention': 'Lo que necesita atención',
};

List<StatementProgress> prioritizedStatements(
  CardStatementData data,
  DateTime today,
) {
  final rows = data.statements
      .where(isCurrentStatement)
      .map(data.progress)
      .where((p) => !p.settled)
      .toList();
  int urgency(StatementProgress p) {
    final due = statementDate(p.statement['due_date']);
    if (due != null &&
        daysUntil(due, today) < 0 &&
        (p.minimumRemaining ?? 0) > 0)
      return 0;
    if (!p.known) return 1;
    return 2;
  }

  rows.sort((a, b) {
    final rank = urgency(a).compareTo(urgency(b));
    if (rank != 0) return rank;
    final ad = statementDate(a.statement['due_date']);
    final bd = statementDate(b.statement['due_date']);
    final date = ad == null
        ? (bd == null ? 0 : 1)
        : (bd == null ? -1 : ad.compareTo(bd));
    return date != 0
        ? date
        : '${a.statement['id']}'.compareTo('${b.statement['id']}');
  });
  return rows;
}
