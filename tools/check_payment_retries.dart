import 'dart:convert';
import '../lib/data/payment_retry_store.dart';

class Memory implements PaymentRequestStorage {
  final data = <String, String>{};
  bool failWrite = false, failRemove = false;
  @override
  Future<Set<String>> keys() async => data.keys.toSet();
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async {
    if (failWrite) throw StateError('Storage full');
    data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    if (failRemove) throw StateError('Storage unavailable');
    data.remove(key);
  }
}

Future<void> main() async {
  var count = 0;
  void check(bool v, String label) {
    if (!v) throw StateError(label);
    count++;
    print('PASS $label');
  }

  Future<void> rejects(Future<void> Function() action, String label) async {
    var failed = false;
    try {
      await action();
    } catch (_) {
      failed = true;
    }
    check(failed, label);
  }

  final storage = Memory();
  var user = 'u';
  var store = PaymentRetryStore(storage, () => user);
  Map<String, dynamic> request(String id) => {
    'id': id,
    'owner': user,
    'kind': 'payment',
    'params': {'p_amount': '67.050000'},
    'label': 'Test',
    'created_at': '2026-12-24',
  };
  final first = request('op1');
  await store.stage('u', first);
  check(
    (await store.load()).single['id'] == 'op1',
    'Solicitud guardada antes de enviar',
  );
  final server = <String, String>{};
  var writes = 0;
  Future<String> post(Map<String, dynamic> row) async {
    if (!server.containsKey(row['id'])) {
      server[row['id']] = 'saved';
      writes++;
    }
    return server[row['id']]!;
  }

  await rejects(
    () => store.confirm('u', first, (r) async {
      await post(r);
      throw StateError('Response lost');
    }),
    'Respuesta perdida conserva solicitud',
  );
  check(
    (await store.load()).length == 1 && writes == 1,
    'Pago confirmado en servidor sigue recuperable localmente',
  );
  store = PaymentRetryStore(
    storage,
    () => user,
  ); // Recargar app: mismo almacenamiento, sin memoria anterior.
  final reloaded = (await store.load()).single;
  check(
    await store.confirm('u', reloaded, post) == 'saved' && writes == 1,
    'Recargar y reintentar no crea otra operación',
  );
  check((await store.load()).isEmpty, 'Confirmación limpia pendiente');
  storage.failWrite = true;
  await rejects(
    () => store.stage('u', request('op2')),
    'Sin almacenamiento no se autoriza envío',
  );
  storage.failWrite = false;
  await store.stage('u', request('op2'));
  await rejects(
    () => store.stage('u', request('op3')),
    'Pendiente bloquea nuevo pago accidental',
  );
  final changed = {
    ...request('op2'),
    'params': {'p_amount': '68'},
  };
  await rejects(
    () => store.stage('u', changed),
    'Misma clave no cambia importe',
  );
  storage.failRemove = true;
  await store.confirm('u', (await store.load()).single, post);
  check(
    (await store.load()).length == 1,
    'Borrado local fallido conserva entrada',
  );
  storage.failRemove = false;
  final before = writes;
  await store.confirm('u', (await store.load()).single, post);
  check(writes == before, 'Borrado local fallido tampoco duplica al recuperar');
  await store.stage('u', request('op4'));
  user = 'other';
  check((await store.load()).isEmpty, 'No muestra solicitudes de otra sesión');
  await rejects(
    () => store.confirm('u', first, post),
    'Cambio de sesión bloquea envío',
  );
  user = 'u';
  await rejects(
    () async => store.confirm('u', (await store.load()).single, (r) async {
      final saved = await post(r);
      user = 'other';
      return saved;
    }),
    'Cambio de sesión tras respuesta no borra entrada ajena',
  );
  user = 'u';
  check(
    (await store.load()).length == 1,
    'Conserva solicitud al cambiar de sesión',
  );
  await store.acknowledged('u', 'op4');
  storage.data['${store.prefix('u')}fake'] = jsonEncode({
    'id': 'fake',
    'owner': 'other',
    'params': {},
    'kind': 'payment',
  });
  await rejects(
    () => store.load(),
    'Entrada manipulada no se oculta como lista vacía',
  );
  print('$count RETRY CHECKS PASSED');
}
