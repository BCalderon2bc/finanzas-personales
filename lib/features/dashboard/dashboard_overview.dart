import 'dart:async' as dart_async;

import '../../core/supabase_client.dart';
import '../../data/finance_read_repository.dart';
import '../../utils/money.dart';
import 'dashboard_aggregation.dart';
import 'dashboard_models.dart';

export 'dashboard_models.dart';

dart_async.Future<DashboardOverview> loadDashboardOverview(
  DateTime month, {
  DateTime? until,
}) async {
  final period = until == null
      ? DashboardPeriod.forMonth(month)
      : DashboardPeriod(month, until);
  final user = supabase.auth.currentUser;

  if (user == null) {
    throw StateError('Debes iniciar sesión nuevamente.');
  }

  final from = period.previous.start;
  final untilExclusive = DateTime(
    period.end.year,
    period.end.month,
    period.end.day + 1,
  );
  final snapshot = await loadDashboardSnapshot(
    user.id,
    from,
    untilExclusive,
    period.start,
    period.end,
  );
  final rows = snapshot.rows;

  if (supabase.auth.currentUser?.id != user.id) {
    throw StateError('La sesión cambió. Actualiza el panel.');
  }

  return buildDashboardOverview(
    period,
    rows: rows,
    today: DateTime.now(),
    accountBalances: snapshot.balances,
    budgetSpending: {
      for (final b in rows[3]) '${b['id']}': moneyCents(b['spent_amount']),
    },
  );
}
