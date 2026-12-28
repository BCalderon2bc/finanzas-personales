import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../core/supabase_client.dart';
import '../features/tools/tools_repository.dart' show toolOperationId;
import 'productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import 'payment_retry_store.dart';

class _PaymentPreferences implements PaymentRequestStorage {
  final preferences = SharedPreferencesAsync();
  @override
  Future<Set<String>> keys() => preferences.getKeys();
  @override
  Future<String?> read(String k) => preferences.getString(k);
  @override
  Future<void> write(String k, String v) => preferences.setString(k, v);
  @override
  Future<void> remove(String k) => preferences.remove(k);
}

final paymentRequestsChanged = ValueNotifier<int>(0);
final _store = PaymentRetryStore(_PaymentPreferences(), productivityUser);
bool _posting = false, _staging = false;
Future<List<Map<String, dynamic>>> pendingFinancialPayments() => _store.load();
Future<dynamic> paymentRpc(String name, Map<String, dynamic> data) async {
  final uid = productivityUser();
  try {
    final result = await supabase.rpc(name, params: data);
    checkProductivityUser(uid);
    return result;
  } on PostgrestException catch (e) {
    if (['PGRST202', '42883'].contains(e.code))
      throw StateError('Falta instalar el SQL de pagos seguros y lecturas.');
    throw StateError(e.message);
  }
}

String _confirmedId(dynamic value) {
  if (value is! String ||
      !RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(value))
    throw StateError('No se pudo verificar la confirmación del servidor.');
  return value;
}

Future<String> retryFinancialPayment(Map<String, dynamic> row) async {
  if (_posting)
    throw StateError('Hay un pago en proceso. Espera su respuesta.');
  final uid = productivityUser();
  if (row['owner'] != uid) throw StateError('La sesión cambió.');
  _posting = true;
  try {
    return await _store.confirm(
      uid,
      row,
      (r) async => _confirmedId(
        await paymentRpc('app_confirm_payment_v1', {
          'p_operation': r['id'],
          'p_kind': r['kind'],
          'p_data': r['params'],
        }),
      ),
    );
  } finally {
    _posting = false;
    paymentRequestsChanged.value++;
  }
}

Future<String> confirmFinancialPayment(
  String uid,
  String kind,
  Map<String, dynamic> params, {
  required String label,
  bool hasReceipt = false,
}) async {
  checkProductivityUser(uid);
  final row = <String, dynamic>{
    'id': toolOperationId(),
    'owner': uid,
    'kind': kind,
    'params': Map<String, dynamic>.from(jsonDecode(jsonEncode(params)) as Map),
    'label': label,
    'has_receipt': hasReceipt,
    'created_at': DateTime.now().toUtc().toIso8601String(),
  };
  if (_posting || _staging) throw StateError('Hay un pago en proceso.');
  _staging = true;
  try {
    await _store.stage(uid, row);
  } finally {
    _staging = false;
  }
  paymentRequestsChanged.value++;
  try {
    return await retryFinancialPayment(row);
  } catch (e) {
    throw StateError(
      'Pago por confirmar. No registres otro: abre Pagos por confirmar para reintentar o cancelar la solicitud. Detalle: $e',
    );
  }
}

Future<Map<String, dynamic>> cancelFinancialPayment(
  Map<String, dynamic> row,
) async {
  if (_posting) throw StateError('Hay un pago en proceso.');
  final uid = productivityUser();
  if (row['owner'] != uid) throw StateError('La sesión cambió.');
  _posting = true;
  try {
    final result = Map<String, dynamic>.from(
      await paymentRpc('app_cancel_payment_request_v1', {
            'p_operation': row['id'],
          })
          as Map,
    );
    if (result['cancelled'] is! bool)
      throw StateError('No se pudo verificar la cancelación.');
    if (result['cancelled'] != true) _confirmedId(result['result_id']);
    checkProductivityUser(uid);
    await _store.acknowledged(uid, '${row['id']}');
    return result;
  } finally {
    _posting = false;
    paymentRequestsChanged.value++;
  }
}
