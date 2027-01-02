import '../../core/supabase_client.dart';
import '../../data/finance_read_repository.dart';
import '../../utils/money.dart';
import '../statistics/line_evolution_repository.dart';
import 'account_month_logic.dart';

class AccountMonthSnapshot {
  const AccountMonthSnapshot({
    required this.page,
    required this.incoming,
    required this.outgoing,
  });
  final MovementPage page;
  final int incoming, outgoing;
  int get net => accountMonthNet(incoming, outgoing);
}

Future<AccountMonthSnapshot> loadAccountMonth(
  String uid,
  String accountId,
  String currency,
  DateTime month,
) async {
  void session() {
    if (supabase.auth.currentUser?.id != uid)
      throw StateError('La sesión cambió. Actualiza la pantalla.');
  }

  session();
  if (!['USD', 'NIO'].contains(currency))
    throw StateError('Moneda no admitida.');
  final from = accountMonthStart(month), until = accountMonthEnd(month);
  // Aggregates cover the whole month; the list is independently paginated.
  Future<Map<String, dynamic>> total(String kind) => loadLineData(
    LineQuery(
      source: 'accounts',
      kind: kind,
      start: from,
      end: until,
      currency: currency,
      entity: accountId,
    ),
  );
  final values = await Future.wait<Object>([
    loadMovementPage(
      uid,
      accountId: accountId,
      from: from,
      until: until,
      pageSize: 25,
    ),
    total('all_income'),
    total('all_expense'),
  ]);
  session();
  final credits = values[1] as Map<String, dynamic>,
      debits = values[2] as Map<String, dynamic>;
  if ((credits['skipped'] as num? ?? 0) != 0 ||
      (debits['skipped'] as num? ?? 0) != 0) {
    throw StateError(
      'Hay movimientos sin tasa; revisa sus monedas antes de mostrar los totales.',
    );
  }
  final result = AccountMonthSnapshot(
    page: values[0] as MovementPage,
    incoming: moneyCents(credits['total']),
    outgoing: moneyCents(debits['total']),
  );
  result.net; // Validate precision before publishing the snapshot.
  for (final row in result.page.rows) {
    accountMovementEffect(row, accountId, currency);
  }
  return result;
}
