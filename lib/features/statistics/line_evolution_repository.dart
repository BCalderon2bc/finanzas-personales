import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;

Future<Map<String, dynamic>> lineOptions() async {
  final uid = productivityUser();
  final raw = await supabase.rpc('app_stat_line_options_v1');
  checkProductivityUser(uid);
  return Map<String, dynamic>.from(raw as Map);
}

class LineQuery {
  const LineQuery({
    required this.source,
    required this.kind,
    required this.start,
    required this.end,
    required this.currency,
    this.entity,
  });
  final String source, kind, currency;
  final DateTime start, end;
  final String? entity;
  Map<String, dynamic> get params => {
    'p_source': source,
    'p_kind': kind,
    'p_from': DateTime(
      start.year,
      start.month,
      start.day,
    ).toUtc().toIso8601String(),
    'p_until': DateTime(
      end.year,
      end.month,
      end.day + 1,
    ).toUtc().toIso8601String(),
    'p_entity': entity,
    'p_currency': currency,
    'p_offset': DateTime.now().timeZoneOffset.inMinutes,
  };
}

Future<Map<String, dynamic>> loadLineData(
  LineQuery query, {
  bool detail = false,
  Map<String, dynamic>? cursor,
}) async {
  final uid = productivityUser();
  final raw = await supabase.rpc(
    detail ? 'app_stat_line_detail_v1' : 'app_stat_line_series_v1',
    params: {...query.params, if (detail) 'p_cursor': cursor},
  );
  checkProductivityUser(uid);
  return Map<String, dynamic>.from(raw as Map);
}
