import 'dart:convert';

abstract interface class PaymentRequestStorage {
  Future<Set<String>> keys();
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

/// Una entrada por operación y usuario; se conserva hasta tener confirmación.
class PaymentRetryStore {
  PaymentRetryStore(this.storage, this.owner);
  final PaymentRequestStorage storage;
  final String Function() owner;
  String prefix(String uid) => 'mi_billete_payment_v1:$uid:';
  void check(String uid) {
    if (owner() != uid) throw StateError('La sesión cambió.');
  }

  Future<List<Map<String, dynamic>>> load() async {
    final uid = owner(), result = <Map<String, dynamic>>[];
    for (final key in await storage.keys()) {
      if (!key.startsWith(prefix(uid))) continue;
      final raw = await storage.read(key);
      check(uid);
      if (raw == null) continue;
      final row = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (row['owner'] != uid ||
          key != '${prefix(uid)}${row['id']}' ||
          row['params'] is! Map ||
          row['kind'] is! String)
        throw StateError(
          'No se pudo verificar un pago pendiente de este dispositivo.',
        );
      result.add(row);
    }
    check(uid);
    result.sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
    return result;
  }

  Future<void> stage(String uid, Map<String, dynamic> row) async {
    check(uid);
    if (row['owner'] != uid) throw StateError('Solicitud de otro usuario.');
    final pending = await load();
    if (pending.any((r) => r['id'] != row['id']))
      throw StateError('Resuelve primero el pago por confirmar.');
    final key = '${prefix(uid)}${row['id']}', raw = jsonEncode(row);
    final old = await storage.read(key);
    if (old != null && old != raw)
      throw StateError('El reintento debe conservar los datos.');
    check(uid);
    await storage.write(key, raw);
    if (await storage.read(key) != raw)
      throw StateError(
        'No se pudo conservar la solicitud; no se envió el pago.',
      );
    check(uid);
  }

  Future<String> confirm(
    String uid,
    Map<String, dynamic> row,
    Future<String> Function(Map<String, dynamic>) post,
  ) async {
    check(uid);
    final result = await post(row);
    check(uid);
    // Si falla el borrado local, repetir sigue siendo seguro con el mismo ID.
    try {
      await storage.remove('${prefix(uid)}${row['id']}');
    } catch (_) {}
    return result;
  }

  Future<void> acknowledged(String uid, String operation) async {
    check(uid);
    await storage.remove('${prefix(uid)}$operation');
  }
}
