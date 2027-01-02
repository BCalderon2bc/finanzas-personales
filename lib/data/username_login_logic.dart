String normalizeUsername(String value) => value.trim().toLowerCase();
String? usernameError(String? value) =>
    RegExp(r'^[a-z][a-z0-9_]{2,29}$').hasMatch(normalizeUsername(value ?? ''))
    ? null
    : 'Usa 3–30 caracteres: letra inicial, luego a-z, 0-9 o _. Sin espacios ni tildes.';

String? loginIdentifierError(String? value, {bool registering = false}) {
  final identifier = (value ?? '').trim();
  if (identifier.isEmpty) {
    return registering
        ? 'Escribe tu correo electrónico'
        : 'Escribe tu correo o nombre de usuario';
  }
  if (!registering && !identifier.contains('@')) {
    return usernameError(identifier);
  }
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(identifier)) {
    return 'Usa el correo de tu cuenta, como nombre@ejemplo.com';
  }
  return null;
}

typedef PasswordLogin =
    Future<void> Function(String identifier, String password);

/// Dispatches to the existing authentication providers. Passwords are passed
/// exactly as entered; only the username is canonicalized.
Future<void> authenticateLoginIdentifier(
  String identifier,
  String password, {
  required PasswordLogin emailLogin,
  required PasswordLogin usernameLogin,
}) async {
  final error = loginIdentifierError(identifier);
  if (error != null) throw FormatException(error);
  if (password.isEmpty) throw const FormatException('Ingresa tu contraseña');
  final value = identifier.trim();
  if (value.contains('@')) {
    await emailLogin(value, password);
  } else {
    await usernameLogin(normalizeUsername(value), password);
  }
}
