import '../core/supabase_client.dart';
import 'productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../features/credit_cards/card_tools_logic.dart' show cardToolTitles;

typedef CardToolRow = Map<String, dynamic>;
List<CardToolRow> cardToolRows(dynamic value) => [
  for (final row in value as List? ?? const [])
    Map<String, dynamic>.from(row as Map),
];
String cardToolsIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CardToolsRepository {
  Future<CardToolRow> load(
    String cardId,
    String kind, {
    DateTime? month,
    CardToolRow? cursor,
    String? group,
    String? currency,
  }) async {
    if (!cardToolTitles.containsKey(kind) && kind != 'recurring_detail')
      throw ArgumentError('Sección desconocida');
    final uid = productivityUser(), now = DateTime.now();
    final raw = await supabase.rpc(
      'app_card_tools_v1',
      params: {
        'p_card': cardId,
        'p_kind': kind,
        'p_today': cardToolsIso(now),
        'p_month': month == null ? null : cardToolsIso(month),
        'p_offset': now.timeZoneOffset.inMinutes,
        'p_cursor': cursor,
        'p_group': group,
        'p_currency': currency,
      },
    );
    checkProductivityUser(uid);
    return Map<String, dynamic>.from(raw as Map);
  }

  Future<void> apply(String statement, String payment) async {
    final uid = productivityUser();
    await supabase.rpc(
      'app_card_apply_unassigned_v1',
      params: {'p_statement': statement, 'p_payment': payment},
    );
    checkProductivityUser(uid);
  }

  Future<void> organize(
    CardToolRow row, {
    DateTime? postedOn,
    String? statement,
    String? recurringLabel,
  }) async {
    final uid = productivityUser();
    await supabase.rpc(
      'app_card_set_metadata_v1',
      params: {
        'p_transaction': row['id'],
        'p_posted_on': postedOn == null ? null : cardToolsIso(postedOn),
        'p_statement': statement,
        'p_recurring_label': recurringLabel,
        'p_expected': {
          for (final key in [
            'posted_on',
            'billed_statement_id',
            'recurring_label',
          ])
            key: row[key],
        },
      },
    );
    checkProductivityUser(uid);
  }
}
