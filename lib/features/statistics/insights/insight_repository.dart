import '../../planning/planning_repository.dart' show loadPlanning;
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'insight_cache.dart';
import '../../../core/supabase_client.dart';
import '../../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../../data/finance_read_repository.dart';
import '../../../data/card_statement_repository.dart';
import '../../credit_cards/credit_card_balances.dart';
import 'insight_logic.dart';

/// Caché de pantalla, limitada, ligada a usuario y revisión. No persiste datos.
class InsightRepository extends ChangeNotifier {
  final _cache = InsightCache<InsightRow>();
  void clear() {
    _cache.clear();
    notifyListeners();
  }

  Future<InsightRow> load(
    String kind,
    DateTime month,
    String currency,
    Object revision,
  ) {
    final uid = productivityUser();
    final group = {'comparison', 'calendar', 'closing'}.contains(kind)
        ? 'flows'
        : kind;
    final through = insightDay(insightThrough(month, DateTime.now()));
    final effectiveCurrency =
        {
          'bridge',
          'card',
          'planning',
          'review',
          'annual_cards',
          'monthly_cards',
          'collections',
          'priority',
          'incoming',
          'fixed',
        }.contains(group)
        ? 'native'
        : currency;
    final key =
        '$uid|$revision|$group|${insightDay(month)}|$through|$effectiveCurrency';
    return _cache.get(key, () => _read(group, month, currency, uid));
  }

  Future<InsightRow> _read(
    String group,
    DateTime month,
    String currency,
    String uid,
  ) async {
    dynamic raw;
    if ({'purchases', 'incoming', 'fixed'}.contains(group)) {
      raw = await supabase.rpc(
        'app_home_highlights_v1',
        params: {
          'p_kind': group,
          'p_today': insightDay(DateTime.now()),
          'p_currency': currency,
          'p_offset': DateTime.now().timeZoneOffset.inMinutes,
        },
      );
    } else if (group == 'priority') {
      final data = await loadCurrentCardStatements(uid);
      final cards = await supabase
          .from('credit_cards')
          .select('id,card_reference,financial_institutions(name)')
          .eq('user_id', uid)
          .order('id')
          .limit(501);
      if (cards.length > 500)
        throw StateError('Demasiadas tarjetas para este resumen.');
      raw = {
        'statements': data.statements,
        'links': data.links,
        'payments': data.payments,
        'credits': data.credits,
        'cards': cards,
      };
    } else if (group == 'planning') {
      raw = await loadPlanning();
    } else if ({
      'income_use',
      'review',
      'growth',
      'annual_cards',
      'monthly_cards',
      'collections',
    }.contains(group)) {
      final today = DateTime.now();
      final params = <String, dynamic>{
        'p_offset': today.timeZoneOffset.inMinutes,
      };
      if (group != 'annual_cards') params['p_month'] = insightDay(month);
      if ({'income_use', 'growth'}.contains(group))
        params['p_currency'] = currency;
      if ({'annual_cards', 'monthly_cards', 'collections'}.contains(group))
        params['p_today'] = insightDay(today);
      if (group == 'annual_cards') params['p_year'] = month.year;
      final name = {
        'income_use': 'app_income_use_v1',
        'review': 'app_home_review_brief_v1',
        'growth': 'app_growing_expenses_v1',
        'annual_cards': 'app_card_annual_costs_v1',
        'monthly_cards': 'app_card_monthly_costs_v1',
        'collections': 'app_collection_brief_v1',
      }[group]!;
      raw = await supabase.rpc(name, params: params);
    } else if (group == 'card') {
      final values = await Future.wait<dynamic>([
        supabase
            .from('credit_cards')
            .select(
              'id,name,card_reference,currency,credit_limit,opening_balance,opening_balance_usd,opening_balance_nio,limit_exchange_rate,is_active,financial_institutions(name)',
            )
            .eq('user_id', uid)
            .order('id')
            .limit(501),
        loadCompactCardRows(uid),
        supabase
            .from('credit_card_holds')
            .select('id,credit_card_id,currency,amount,status')
            .eq('user_id', uid)
            .eq('status', 'active')
            .order('id')
            .limit(501),
        loadCurrentCardStatements(uid),
      ]);
      checkProductivityUser(uid);
      if (insightRows(values[0]).length > 500 ||
          insightRows(values[2]).length > 500) {
        throw StateError(
          'El resumen supera 500 tarjetas o flotantes activos. Revisa desde Tarjetas; no se muestra un disponible parcial.',
        );
      }
      final statements = values[3] as CardStatementData;
      raw = {
        'cards': values[0],
        'movements': [
          ...insightRows(values[1]),
          ...cardBonifiableReservations(statements.statements),
          for (final h in insightRows(values[2]))
            {...h, 'transaction_type': 'pending_purchase'},
        ],
      };
    } else {
      final params = <String, dynamic>{'p_month': insightDay(month)};
      if (group != 'wealth')
        params['p_offset'] = month.timeZoneOffset.inMinutes;
      if (group != 'bridge') params['p_currency'] = currency;
      if (group == 'flows')
        params['p_through'] = insightDay(insightThrough(month, DateTime.now()));
      raw = await supabase.rpc('app_insight_${group}_v1', params: params);
    }
    checkProductivityUser(uid);
    return Map<String, dynamic>.from(raw as Map);
  }

  Future<InsightRow> day(
    DateTime month,
    DateTime? day,
    String currency, {
    InsightRow? cursor,
  }) async {
    final uid = productivityUser();
    final raw = await supabase.rpc(
      'app_insight_flows_v1',
      params: {
        'p_month': insightDay(month),
        'p_through': insightDay(insightThrough(month, DateTime.now())),
        'p_currency': currency,
        'p_offset': month.timeZoneOffset.inMinutes,
        'p_detail_day': day == null ? null : insightDay(day),
        'p_cursor': cursor,
        'p_details': true,
      },
    );
    checkProductivityUser(uid);
    return Map<String, dynamic>.from(raw as Map);
  }
}
