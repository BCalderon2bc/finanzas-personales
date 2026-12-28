import '../lib/data/username_login_logic.dart';

int checks = 0;
void check(bool ok, String name) {
  if (!ok) throw StateError(name);
  checks++;
  print('PASS $name');
}

void main() {
  check(
    normalizeUsername(' Brandon_123 ') == 'brandon_123',
    'Names canonicalized without changing password input',
  );
  check(usernameError('abc') == null, 'Three-character minimum accepted');
  check(usernameError('a' * 30) == null, 'Thirty-character maximum accepted');
  check(usernameError('a' * 31) != null, 'Overlong name rejected');
  check(usernameError('ab') != null, 'Short name rejected');
  check(usernameError('1abc') != null, 'Name must start with letter');
  check(
    usernameError('abc_123') == null,
    'Digits and underscores supported after first letter',
  );
  check(
    usernameError('user@example.com') != null,
    'Email is not accepted as username',
  );
  check(usernameError('user name') != null, 'Internal whitespace rejected');
  check(usernameError('josé') != null, 'Accented name clearly rejected');
  check(usernameError('') != null, 'Empty name rejected');
  check(
    usernameError('USER_NAME') == null,
    'Uppercase input uses same canonical namespace',
  );
  print('OK $checks username logic checks');
}
