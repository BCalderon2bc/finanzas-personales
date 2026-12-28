import 'dart:convert';
import 'tools_logic.dart';

abstract interface class PendingStorage {
  Future<Set<String>> getKeys();
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);
}

class PendingStore {
  PendingStore(this.storage, this.owner);
  final PendingStorage storage;
  final String Function() owner;
  String prefix(String uid) => 'mi_billete_pending_v1:$uid:';
  void check(String uid) {
    if (owner() != uid) throw StateError('La sesión cambió.');
  }

  Future<int> count() async {
    final uid = owner();
    final keys = await storage.getKeys();
    check(uid);
    return keys.where((k) => k.startsWith(prefix(uid))).length;
  }

  Future<List<ToolRow>> load() async {
    final uid = owner();
    final rows = <ToolRow>[];
    for (final k in await storage.getKeys()) {
      if (!k.startsWith(prefix(uid))) continue;
      final s = await storage.getString(k);
      if (s != null) {
        final row = Map<String, dynamic>.from(jsonDecode(s) as Map);
        if (row['owner'] != uid)
          throw StateError('Pendiente local con propietario inválido.');
        rows.add(row);
      }
    }
    check(uid);
    rows.sort((a, b) {
      final cmp = '${a['created_at']}'.compareTo('${b['created_at']}');
      return cmp == 0 ? '${a['id']}'.compareTo('${b['id']}') : cmp;
    });
    return rows;
  }

  Future<List<String>> enqueue(List<ToolRow> records) async {
    final uid = owner(), p = prefix(owner());
    final keys = (await storage.getKeys())
        .where((k) => k.startsWith(p))
        .toSet();
    final missing = records
        .map((r) => '$p${r['id']}')
        .where((k) => !keys.contains(k))
        .toSet();
    if (keys.length + missing.length > 1000)
      throw StateError('Sincroniza la cola: límite de 1,000 registros.');
    final ids = <String>[];
    for (final record in records) {
      check(uid);
      final id = '${record['id']}', key = '$p$id';
      final existing = keys.contains(key) ? await storage.getString(key) : null;
      if (existing != null) {
        if (jsonEncode((jsonDecode(existing) as Map)['row']) !=
            jsonEncode(record['row']))
          throw StateError('Operación con otros datos.');
      } else {
        final value = jsonEncode({
          'id': id,
          'owner': uid,
          'row': record['row'],
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        await storage.setString(key, value);
        if (await storage.getString(key) != value)
          throw StateError(
            'No se pudo conservar el registro en este dispositivo.',
          );
        keys.add(key);
      }
      ids.add(id);
    }
    return ids;
  }

  Future<String> confirm(
    String operation,
    ToolRow row,
    Future<String> Function(ToolRow item) post,
  ) async {
    final uid = owner();
    await enqueue([
      {'id': operation, 'row': row},
    ]);
    check(uid);
    final saved = await post({'id': operation, 'row': row});
    check(uid);
    try {
      await storage.remove('${prefix(uid)}$operation');
    } catch (_) {
      /* The retained copy is acknowledged safely by the next retry. */
    }
    return saved;
  }

  Future<void> discard(String id) async {
    final uid = owner();
    await storage.remove('${prefix(uid)}$id');
  }

  Future<String?> synchronize(
    Future<void> Function(String uid, ToolRow item) post,
  ) async {
    final uid = owner();
    for (final item in await load()) {
      check(uid);
      try {
        await post(uid, item);
        check(uid);
        await storage.remove('${prefix(uid)}${item['id']}');
      } catch (e) {
        return 'Pendiente ${item['row']['description'] ?? ''}: $e';
      }
    }
    return null;
  }
}
