import 'username_login_logic.dart';
export 'username_login_logic.dart';
import '../core/supabase_client.dart';
import 'productivity_repository.dart'
    show productivityUser, checkProductivityUser;

Future<Map<String, dynamic>?> loadUsernameLogin() async {
  final owner = productivityUser();
  final row = await supabase
      .from('app_username_logins_v1')
      .select('username,enabled,updated_at')
      .eq('user_id', owner)
      .maybeSingle();
  checkProductivityUser(owner);
  return row;
}

Future<void> saveUsernameLogin(
  String owner,
  String username,
  bool enabled,
  String? expected,
) async {
  checkProductivityUser(owner);
  await supabase.rpc(
    'app_set_username_login_v1',
    params: {
      'p_username': normalizeUsername(username),
      'p_enabled': enabled,
      'p_expected': expected,
    },
  );
  checkProductivityUser(owner);
}

Future<void> signInWithUsername(String username, String password) async {
  final response = await supabase.functions.invoke(
    'username-login',
    body: {'username': normalizeUsername(username), 'password': password},
  );
  final data = response.data;
  if (response.status != 200 ||
      data is! Map ||
      data['refresh_token'] is! String)
    throw StateError('No se pudo iniciar sesión por usuario.');
  await supabase.auth.setSession(data['refresh_token'] as String);
}

Future<void> signInWithLoginIdentifier(String identifier, String password) =>
    authenticateLoginIdentifier(
      identifier,
      password,
      emailLogin: (email, password) async {
        await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
      },
      usernameLogin: signInWithUsername,
    );
