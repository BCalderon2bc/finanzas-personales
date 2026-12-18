import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/supabase_client.dart';
import 'browser_stub.dart'
    if (dart.library.js_interop) 'browser_web.dart'
    as browser;

class WebPushService {
  WebPushService._();
  static final instance = WebPushService._();
  final pending = ValueNotifier<Map<String, dynamic>?>(null);
  StreamSubscription<Map<String, dynamic>>? _taps;
  StreamSubscription? _auth;
  int _generation = 0;
  bool get isWeb => kIsWeb;
  void start() {
    if (!isWeb || _auth != null || _taps != null) return;
    _taps = browser.browserPushTaps.listen((tap) {
      pending.value = tap;
    });
    _auth = supabase.auth.onAuthStateChange.listen((_) {
      unawaited(sync());
    });
    unawaited(sync());
  }

  Future<Map<String, dynamic>> status() => browser.browserPushCall('status');
  Future<void> sync() async {
    if (!isWeb) return;
    final gen = ++_generation, uid = supabase.auth.currentUser?.id;
    try {
      final state = await browser.browserPushCall('subscription');
      if (gen != _generation || supabase.auth.currentUser?.id != uid) return;
      if (state['owner'] != null && state['owner'] != uid) {
        await browser.browserPushCall('detach');
        return;
      }
      if (uid != null &&
          state['owner'] == uid &&
          state['enabled'] == true &&
          state['subscription'] != null) {
        await supabase.rpc(
          'app_register_push_device_v1',
          params: {
            'p_id': state['id'],
            'p_subscription': state['subscription'],
          },
        );
      }
    } catch (_) {
      /* El envío es opcional: no bloquear el acceso a las finanzas. */
    }
  }

  Future<void> enable() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) throw StateError('Inicia sesión nuevamente.');
    final gen = ++_generation;
    final state = await browser.browserPushCall('enable');
    if (gen != _generation || supabase.auth.currentUser?.id != uid) {
      await browser.browserPushCall('detach');
      throw StateError('La sesión cambió.');
    }
    try {
      await supabase.rpc(
        'app_register_push_device_v1',
        params: {'p_id': state['id'], 'p_subscription': state['subscription']},
      );
      if (gen != _generation || supabase.auth.currentUser?.id != uid) {
        await browser.browserPushCall('detach');
        throw StateError('La sesión cambió.');
      }
      await browser.browserPushCall('bind', {'owner': uid});
    } catch (_) {
      await browser.browserPushCall('detach');
      rethrow;
    }
  }

  Future<void> detach() async {
    if (!isWeb) return;
    ++_generation;
    final uid = supabase.auth.currentUser?.id;
    try {
      final state = await status();
      if (uid != null && state['owner'] == uid && state['id'] != null) {
        await supabase.rpc(
          'app_unregister_push_device_v1',
          params: {'p_id': state['id']},
        );
      }
    } finally {
      pending.value = null;
      await browser.browserPushCall('detach');
    }
  }

  Future<void> test() async {
    final uid = supabase.auth.currentUser?.id;
    final state = await status();
    if (uid == null || state['owner'] != uid || state['enabled'] != true)
      throw StateError('Activa primero este navegador.');
    await supabase.rpc(
      'app_queue_push_test_v1',
      params: {'p_device': state['id']},
    );
    if (supabase.auth.currentUser?.id != uid)
      throw StateError('La sesión cambió.');
    await supabase.functions.invoke('web-push-dispatch', body: {'test': true});
  }
}
