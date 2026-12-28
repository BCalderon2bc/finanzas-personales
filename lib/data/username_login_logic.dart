String normalizeUsername(String value) => value.trim().toLowerCase();
String? usernameError(String? value) =>
    RegExp(r'^[a-z][a-z0-9_]{2,29}$').hasMatch(normalizeUsername(value ?? ''))
    ? null
    : 'Usa 3–30 caracteres: empieza con letra a-z; sin tildes, números y guion bajo.';
