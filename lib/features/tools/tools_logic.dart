import '../../utils/money.dart';

typedef ToolRow = Map<String, dynamic>;
String decimalUnits(int units) {
  final a = units.abs();
  return '${units < 0 ? '-' : ''}${a ~/ moneyScale}.${(a % moneyScale).toString().padLeft(6, '0')}';
}

String toolDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// CSV con campos entrecomillados, comillas escapadas y saltos dentro del campo.
List<List<String>> readBankCsv(String input, String delimiter) {
  if (![',', ';', '\t'].contains(delimiter))
    throw const FormatException('Separador inválido.');
  final rows = <List<String>>[];
  var row = <String>[], field = StringBuffer();
  bool quoted = false, closed = false;
  input = input.replaceFirst('\uFEFF', '');
  for (var i = 0; i < input.length; i++) {
    final c = input[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < input.length && input[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
          closed = true;
        }
      } else {
        field.write(c);
      }
      continue;
    }
    if (c == '"') {
      if (field.isNotEmpty || closed)
        throw const FormatException('Comillas CSV inválidas.');
      quoted = true;
    } else if (c == delimiter) {
      row.add(field.toString());
      field = StringBuffer();
      closed = false;
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++;
      row.add(field.toString());
      if (row.any((x) => x.trim().isNotEmpty)) rows.add(row);
      row = [];
      field = StringBuffer();
      closed = false;
    } else {
      if (closed && c.trim().isNotEmpty)
        throw const FormatException('Texto después de comillas.');
      if (!closed) field.write(c);
    }
    if (rows.length > 1001)
      throw const FormatException('Importa hasta 1,000 filas por archivo.');
  }
  if (quoted) throw const FormatException('El CSV termina dentro de un campo.');
  row.add(field.toString());
  if (row.any((x) => x.trim().isNotEmpty)) rows.add(row);
  if (rows.length < 2 || rows.length > 1001)
    throw const FormatException(
      'El archivo debe contener encabezados y hasta 1,000 movimientos.',
    );
  return rows;
}

int bankAmount(String raw, String decimals) {
  var s = raw.trim().replaceAll(RegExp(r'(C\$|US\$|USD|NIO|\$|\s)'), '');
  final parentheses = s.startsWith('(') && s.endsWith(')');
  if (parentheses) s = '-${s.substring(1, s.length - 1)}';
  final group = decimals == '.' ? ',' : '.';
  if (s.contains(group)) {
    final escaped = RegExp.escape(group), dot = RegExp.escape(decimals);
    if (!RegExp('^-?\\d{1,3}($escaped\\d{3})+($dot\\d{1,6})?\$').hasMatch(s))
      throw FormatException('Separadores inválidos: $raw');
    s = s.replaceAll(group, '');
  }
  return moneyCents(s.replaceAll(decimals, '.'));
}

DateTime bankDate(String raw, String format) {
  final text = raw.trim();
  if (format == 'ISO') {
    final match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})(?:[ T].*)?$',
    ).firstMatch(text);
    if (match == null) throw FormatException('Fecha ISO inválida: $raw');
    return _date(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  }
  final p = text.split(RegExp(r'[/.-]'));
  if (p.length != 3) throw FormatException('Fecha inválida: $raw');
  final n = p.map(int.parse).toList();
  return _date(
    n[2],
    format == 'DMY' ? n[1] : n[0],
    format == 'DMY' ? n[0] : n[1],
  );
}

DateTime _date(int y, int m, int d) {
  final v = DateTime(y, m, d, 12);
  if (y < 1900 || y > 2200 || v.year != y || v.month != m || v.day != d)
    throw const FormatException('Fecha fuera de rango.');
  return v;
}

ToolRow? matchingRule(List<ToolRow> items, String type, String description) {
  for (final r in items) {
    final d = Map<String, dynamic>.from(r['data'] as Map);
    if (r['kind'] == 'rule' &&
        d['type'] == type &&
        description.toLowerCase().contains('${d['contains']}'.toLowerCase()))
      return d;
  }
  return null;
}

/// Proyección para categorías. La fila bancaria original nunca se multiplica.
Iterable<ToolRow> categoryParts(ToolRow row) sync* {
  final parts = row['category_splits'];
  if (parts is! List || parts.isEmpty) {
    yield row;
    return;
  }
  var total = 0;
  for (final p in parts) {
    total += moneyCents(p['amount']);
  }
  if (total != moneyCents(row['amount']))
    throw StateError('Distribución de categorías inválida.');
  for (final p in parts)
    yield {
      ...row,
      'category_id': p['category_id'],
      'amount': p['amount'],
      'category_splits': null,
    };
}

List<ToolRow> validRules(ToolRow catalog) {
  final categories = (catalog['categories'] as List)
      .where((c) => c['is_active'] != false)
      .map((c) => c['id'])
      .toSet();
  return [
    for (final r in catalog['items'] as List)
      if (r['kind'] == 'rule' && categories.contains(r['data']['category_id']))
        Map<String, dynamic>.from(r as Map),
  ];
}

List<ToolRow> validateCategorySplit(
  int total,
  List<ToolRow> parts,
  Set<String> categories,
) {
  if (parts.length < 2 || parts.length > 30)
    throw StateError('Divide el movimiento en entre 2 y 30 partes.');
  final result = <ToolRow>[];
  var sum = 0;
  for (final p in parts) {
    if (!categories.contains(p['category_id']))
      throw StateError(
        'Selecciona una categoría válida de este tipo en cada parte.',
      );
    final amount = moneyCents('${p['amount']}'.trim().replaceAll(',', '.'));
    if (amount <= 0) throw StateError('Cada parte debe ser mayor a cero.');
    sum += amount;
    result.add({
      'category_id': p['category_id'],
      'amount': decimalUnits(amount),
    });
  }
  if (sum != total)
    throw StateError('Las partes deben sumar exactamente el importe total.');
  return result;
}
