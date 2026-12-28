import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import 'planning_logic.dart';

Future<Map<String, dynamic>> loadPlanning() async {
  final uid = productivityUser();
  final result = await supabase.rpc(
    'app_cash_planning_snapshot_v1',
    params: {'p_today': planIso(DateTime.now())},
  );
  checkProductivityUser(uid);
  return Map<String, dynamic>.from(result as Map);
}

Future<void> savePlanningRow(
  String table,
  Map<String, dynamic> values,
  Map<String, dynamic>? old,
) async {
  if (!{'app_saving_goals', 'app_cash_plans'}.contains(table))
    throw ArgumentError('Tipo inválido');
  final uid = productivityUser();
  if (old == null) {
    await supabase
        .from(table)
        .insert({...values, 'user_id': uid})
        .select('id')
        .single();
  } else {
    final result = await supabase
        .from(table)
        .update(values)
        .eq('user_id', uid)
        .eq('id', '${old['id']}')
        .eq('updated_at', '${old['updated_at']}')
        .select('id');
    if (result.length != 1)
      throw StateError(
        'El registro cambió. Actualiza antes de volver a guardar.',
      );
  }
  checkProductivityUser(uid);
}

Future<void> deletePlanningRow(String table, Map<String, dynamic> old) async {
  if (!{'app_saving_goals', 'app_cash_plans'}.contains(table))
    throw ArgumentError('Tipo inválido');
  final uid = productivityUser();
  final result = await supabase
      .from(table)
      .delete()
      .eq('user_id', uid)
      .eq('id', '${old['id']}')
      .eq('updated_at', '${old['updated_at']}')
      .select('id');
  checkProductivityUser(uid);
  if (result.length != 1)
    throw StateError(
      'El registro cambió. Actualiza antes de volver a eliminar.',
    );
}

/// Metas abre solo objetivos y metadatos de cuentas; no calcula saldos ni agenda.
Future<Map<String, dynamic>> loadGoalsOnly() async {
  final uid = productivityUser();
  final results = await Future.wait([
    supabase
        .from('accounts')
        .select('id,name,currency,is_active,account_type')
        .eq('user_id', uid)
        .order('name'),
    supabase
        .from('app_saving_goals')
        .select()
        .eq('user_id', uid)
        .eq('archived', false)
        .order('created_at', ascending: false)
        .order('id')
        .limit(201),
    supabase
        .from('app_saving_goals')
        .select()
        .eq('user_id', uid)
        .eq('archived', true)
        .order('created_at', ascending: false)
        .order('id')
        .limit(50),
  ]);
  checkProductivityUser(uid);
  if (results[1].length > 200)
    throw StateError(
      'Hay más de 200 metas activas. Archiva algunas antes de continuar.',
    );
  final goals = {
    for (final g in [...results[1], ...results[2]])
      '${g['id']}': Map<String, dynamic>.from(g),
  };
  return {
    'today': planIso(DateTime.now()),
    'accounts': results[0],
    'goals': goals.values.toList(),
  };
}
