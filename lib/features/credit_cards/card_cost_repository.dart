import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;

typedef CardCostRow = Map<String, dynamic>;
List<CardCostRow> cardCostRows(dynamic raw) => [
  for (final r in raw as List? ?? const []) Map<String, dynamic>.from(r as Map),
];
String cardCostDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
const cardCostLabels = {
  'interest': 'Intereses cobrados',
  'insurance': 'Seguros',
  'fees': 'Comisiones',
  'bonifiable': 'Bonificables pendientes',
};
Future<CardCostRow> loadCardCosts(
  String card, {
  DateTime? from,
  DateTime? through,
}) async {
  final uid = productivityUser(), today = DateTime.now();
  final raw = await supabase.rpc(
    'app_card_cost_summary_v1',
    params: {
      'p_card': card,
      'p_today': cardCostDay(today),
      'p_offset': today.timeZoneOffset.inMinutes,
      'p_from': from == null ? null : cardCostDay(from),
      'p_through': through == null ? null : cardCostDay(through),
    },
  );
  checkProductivityUser(uid);
  return CardCostRow.from(raw as Map);
}

Future<CardCostRow> loadCardCostDetail(
  String card,
  String kind,
  String currency, {
  String? from,
  String? until,
  CardCostRow? cursor,
}) async {
  final uid = productivityUser();
  final raw = await supabase.rpc(
    'app_card_cost_detail_v1',
    params: {
      'p_card': card,
      'p_kind': kind,
      'p_currency': currency,
      'p_from': from,
      'p_until': until,
      'p_offset': DateTime.now().timeZoneOffset.inMinutes,
      'p_cursor': cursor,
    },
  );
  checkProductivityUser(uid);
  return CardCostRow.from(raw as Map);
}
