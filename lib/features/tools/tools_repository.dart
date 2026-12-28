import 'package:flutter/foundation.dart' show ValueNotifier;
import 'pending_store.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import 'tools_logic.dart';
export 'tools_logic.dart';

String toolOperationId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final s = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

Future<dynamic> toolRpc(String name, [ToolRow params = const {}]) async {
  final uid = productivityUser();
  dynamic value;
  try {
    value = await supabase.rpc(name, params: params);
  } on PostgrestException catch (e) {
    if (e.code == 'PGRST202' || e.code == '42883')
      throw StateError(
        'Falta actualizar la base de datos con la migración de herramientas financieras.',
      );
    throw StateError(e.message);
  }
  checkProductivityUser(uid);
  return value;
}

Future<ToolRow> toolsCatalog() async =>
    Map<String, dynamic>.from(await toolRpc('app_tools_catalog_v1') as Map);
List<ToolRow> toolRows(dynamic raw) => [
  for (final v in raw as List) Map<String, dynamic>.from(v as Map),
];
Future<void> saveTool(String kind, ToolRow data, [ToolRow? old]) async {
  await toolRpc('app_tools_save_v1', {
    'p_kind': kind,
    'p_data': data,
    'p_id': old?['id'],
    'p_expected': old?['updated_at'],
  });
}

final _prefs = SharedPreferencesAsync();

class _PendingPreferences implements PendingStorage {
  @override
  Future<Set<String>> getKeys() => _prefs.getKeys();
  @override
  Future<String?> getString(String key) => _prefs.getString(key);
  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);
  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

final pendingMenuChanges = ValueNotifier<int>(0);
void refreshPendingMenu() => pendingMenuChanges.value++;
final _pending = PendingStore(_PendingPreferences(), productivityUser);
Future<int> pendingMovementCount() => _pending.count();
Future<List<ToolRow>> pendingMovements() => _pending.load();
Future<String> enqueueMovement(ToolRow row, {String? operation}) async =>
    (await enqueueBatch([
      {'id': operation ?? toolOperationId(), 'row': row},
    ])).single;
Future<List<String>> enqueueBatch(List<ToolRow> records) async {
  try {
    return await _pending.enqueue(records);
  } finally {
    refreshPendingMenu();
  }
}

Future<void> discardPending(String id) async {
  try {
    await _pending.discard(id);
  } finally {
    refreshPendingMenu();
  }
}

Future<String?> syncPending() async {
  try {
    return await _pending.synchronize((uid, item) async {
      checkProductivityUser(uid);
      await toolRpc('app_post_movement_v1', {
        'p_operation': item['id'],
        'p_row': item['row'],
      });
    });
  } finally {
    refreshPendingMenu();
  }
}

/// Confirmación inmediata con conservación local antes del envío para reintentos.
Future<String> confirmSplitMovement(String operation, ToolRow row) async {
  try {
    return await _pending.confirm(
      operation,
      row,
      (item) async =>
          '${await toolRpc('app_post_movement_v1', {'p_operation': item['id'], 'p_row': item['row']})}',
    );
  } finally {
    refreshPendingMenu();
  }
}

Future<void> cacheTools(ToolRow catalog) async {
  final uid = productivityUser();
  if (catalog['owner'] != uid)
    throw StateError(
      'La sesión cambió. Actualiza las cuentas antes de preparar el dispositivo.',
    );
  await _prefs.setString(
    'mi_billete_catalog_v1:$uid',
    jsonEncode({
      'owner': uid,
      'accounts': catalog['accounts'],
      'categories': catalog['categories'],
      'items': validRules(catalog),
    }),
  );
}

Future<ToolRow?> cachedTools() async {
  final uid = productivityUser();
  final s = await _prefs.getString('mi_billete_catalog_v1:$uid');
  checkProductivityUser(uid);
  return s == null ? null : Map<String, dynamic>.from(jsonDecode(s) as Map);
}
