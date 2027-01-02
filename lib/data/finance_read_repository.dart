import '../core/supabase_client.dart';
import '../utils/money.dart';

typedef FinanceRow = Map<String, dynamic>;
void _session(String uid) {
  if (supabase.auth.currentUser?.id != uid) {
    throw StateError('La sesión cambió. Actualiza la pantalla.');
  }
}

List<FinanceRow> _rows(dynamic value) => [
  for (final row in value as List) Map<String, dynamic>.from(row as Map),
];

Future<Map<String, int>> loadAccountBalances(String uid) async {
  _session(uid);
  final result = await supabase.rpc('app_account_balances_v1');
  _session(uid);
  return {
    for (final row in _rows(result))
      '${row['account_id']}': moneyCents(row['balance']),
  };
}

/// Intervalo UTC [from, until). Los registros originales no se transforman.
Future<List<FinanceRow>> loadAccountPeriod(
  String uid,
  DateTime from,
  DateTime until,
) async {
  _session(uid);
  final result = await supabase.rpc(
    'app_account_period_v1',
    params: {
      'p_from': from.toUtc().toIso8601String(),
      'p_until': until.toUtc().toIso8601String(),
    },
  );
  _session(uid);
  return _rows(result);
}

class MovementPage {
  const MovementPage(this.rows, this.hasMore);
  final List<FinanceRow> rows;
  final bool hasMore;
  Map<String, dynamic>? get cursor => rows.isEmpty
      ? null
      : Map<String, dynamic>.from(rows.last['_cursor'] as Map);
}

Future<MovementPage> loadMovementPage(
  String uid, {
  Map<String, dynamic>? cursor,
  String type = 'all',
  String? accountId,
  DateTime? from,
  DateTime? until,
  String query = '',
  String receipts = 'all',
  int pageSize = 100,
}) async {
  _session(uid);
  if (pageSize < 1 || pageSize > 200) {
    throw ArgumentError.value(pageSize, 'pageSize');
  }
  final raw = await supabase.rpc(
    'app_movement_page_v1',
    params: {
      'p_limit': pageSize,
      'p_cursor': cursor,
      'p_type': type,
      'p_account': accountId,
      'p_query': query,
      'p_receipts': receipts,
      'p_from': from == null
          ? null
          : DateTime(from.year, from.month, from.day).toUtc().toIso8601String(),
      'p_until': until == null
          ? null
          : DateTime(
              until.year,
              until.month,
              until.day + 1,
            ).toUtc().toIso8601String(),
      'p_offset_minutes':
          (cursor?['offset'] as num?)?.toInt() ??
          DateTime.now().timeZoneOffset.inMinutes,
    },
  );
  _session(uid);
  final result = Map<String, dynamic>.from(raw as Map);
  return MovementPage(_rows(result['rows']), result['has_more'] == true);
}

Future<List<FinanceRow>> loadCompactCardRows(
  String uid, {
  DateTime? from,
  DateTime? until,
}) async {
  _session(uid);
  final result = await supabase.rpc(
    'app_card_rows_compact_v1',
    params: {
      'p_from': from?.toUtc().toIso8601String(),
      'p_until': until?.toUtc().toIso8601String(),
    },
  );
  _session(uid);
  return _rows(result);
}

Future<List<FinanceRow>> loadCompactDebtRows(
  String uid,
  DateTime from,
  DateTime until,
) async {
  _session(uid);
  final result = await supabase.rpc(
    'app_debt_rows_compact_v1',
    params: {
      'p_from': from.toUtc().toIso8601String(),
      'p_until': until.toUtc().toIso8601String(),
    },
  );
  _session(uid);
  return _rows(result);
}

Future<List<FinanceRow>> loadDashboardBudgets(
  String uid,
  DateTime from,
  DateTime until,
) async {
  String day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  _session(uid);
  final result = await supabase.rpc(
    'app_dashboard_budgets_v1',
    params: {
      'p_from': day(from),
      'p_until': day(until),
      'p_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
    },
  );
  _session(uid);
  return _rows(result);
}

class WeeklyReadData {
  const WeeklyReadData(this.transactions, this.debts, this.cards);
  final List<FinanceRow> transactions, debts, cards;
}

Future<WeeklyReadData> loadWeeklyMonth(String uid, DateTime month) async {
  _session(uid);
  final result = Map<String, dynamic>.from(
    await supabase.rpc(
          'app_weekly_rows_v1',
          params: {
            'p_from': DateTime(
              month.year,
              month.month,
            ).toUtc().toIso8601String(),
            'p_until': DateTime(
              month.year,
              month.month + 1,
            ).toUtc().toIso8601String(),
          },
        )
        as Map,
  );
  _session(uid);
  return WeeklyReadData(
    _rows(result['transactions']),
    _rows(result['debt_payments']),
    _rows(result['card_payments']),
  );
}

class DashboardReadSnapshot {
  const DashboardReadSnapshot(this.rows, this.balances);
  final List<List<FinanceRow>> rows;
  final Map<String, int> balances;
}

Future<DashboardReadSnapshot> loadDashboardSnapshot(
  String uid,
  DateTime from,
  DateTime until,
  DateTime periodFrom,
  DateTime periodUntil,
) async {
  String day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  _session(uid);
  final raw = Map<String, dynamic>.from(
    await supabase.rpc(
          'app_dashboard_snapshot_v1',
          params: {
            'p_from': from.toUtc().toIso8601String(),
            'p_until': until.toUtc().toIso8601String(),
            'p_period_from': day(periodFrom),
            'p_period_until': day(periodUntil),
            'p_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
          },
        )
        as Map,
  );
  _session(uid);
  return DashboardReadSnapshot(
    [for (final value in raw['rows'] as List) _rows(value)],
    {
      for (final row in _rows(raw['account_balances']))
        '${row['account_id']}': moneyCents(row['balance']),
    },
  );
}
