import 'package:flutter/foundation.dart' show ValueNotifier;
import '../core/supabase_client.dart';
export 'productivity_logic.dart';

final menuPreferencesChanges = ValueNotifier<int>(0);
void refreshMenuPreferences() => menuPreferencesChanges.value++;

String productivityUser() =>
    supabase.auth.currentUser?.id ??
    (throw StateError('Inicia sesión nuevamente.'));
void checkProductivityUser(String id) {
  if (supabase.auth.currentUser?.id != id)
    throw StateError('La sesión cambió.');
}

Future<Map<String, dynamic>> loadPersonalPreferences() async {
  final uid = productivityUser();
  final row = await supabase
      .from('app_user_preferences')
      .select()
      .eq('user_id', uid)
      .maybeSingle();
  checkProductivityUser(uid);
  return row ?? <String, dynamic>{};
}

Future<void> savePersonalPreferences(Map<String, dynamic> values) async {
  final uid = productivityUser();
  await supabase.from('app_user_preferences').upsert({
    ...values,
    'user_id': uid,
  }, onConflict: 'user_id');
  checkProductivityUser(uid);
  if (values.containsKey('menu_hidden')) refreshMenuPreferences();
}
