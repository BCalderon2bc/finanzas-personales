import '../../utils/money.dart';

const notificationKinds = <String, String>{
  'card_due': 'Pagos de tarjeta',
  'card_cut': 'Cortes',
  'installment': 'Cuotas',
  'debt': 'Deudas',
  'receivable': 'Cobros',
  'service': 'Servicios',
};
DateTime? notificationDate(Object? value) {
  final text = '$value';
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return null;
  final date = DateTime.tryParse('${text}T00:00:00Z');
  return date != null && date.toIso8601String().startsWith(text) ? date : null;
}

int notificationDays(Map<String, dynamic> row, DateTime today) =>
    notificationDate(
      row['due_date'],
    )!.difference(DateTime.utc(today.year, today.month, today.day)).inDays;
List<Map<String, dynamic>> sortedNotifications(
  List<Map<String, dynamic>> input,
) {
  final seen = <String>{};
  final result = input
      .where(
        (row) =>
            notificationDate(row['due_date']) != null &&
            seen.add(
              '${row['key'] ?? '${row['kind']}:${row['entity_id']}:${row['due_date']}'}',
            ),
      )
      .toList();
  result.sort((a, b) {
    final day = '${a['due_date']}'.compareTo('${b['due_date']}');
    return day != 0 ? day : '${a['key'] ?? ''}'.compareTo('${b['key'] ?? ''}');
  });
  return result;
}

String shortNotificationDate(Object? value) {
  final date = notificationDate(value);
  return date == null
      ? 'Fecha por revisar'
      : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

({String title, String body, int total}) buildNotificationDigest(
  List<Map<String, dynamic>> input,
  DateTime today, {
  bool hide = true,
}) {
  final rows = sortedNotifications(input);
  if (rows.isEmpty)
    return (
      title: 'Mi Billete · Resumen diario',
      body: 'No hay compromisos pendientes con tus filtros actuales.',
      total: 0,
    );
  final overdue = rows.where((r) => notificationDays(r, today) < 0).length;
  final due = rows.where((r) => notificationDays(r, today) == 0).length;
  final upcoming = rows.length - overdue - due;
  final urgency = [
    if (overdue > 0) '$overdue ${overdue == 1 ? 'vencido' : 'vencidos'}',
    if (due > 0) '$due para hoy',
    if (upcoming > 0) '$upcoming ${upcoming == 1 ? 'próximo' : 'próximos'}',
  ].join(' · ');
  final counts = [
    for (final kind in notificationKinds.entries)
      if (rows.any((r) => r['kind'] == kind.key))
        '${kind.value}: ${rows.where((r) => r['kind'] == kind.key).length}',
  ].join(' · ');
  final lines = [urgency, counts];
  if (!hide) {
    for (final row in rows.take(3)) {
      final days = notificationDays(row, today),
          label = days < 0
              ? 'Venció'
              : days == 0
              ? 'Hoy'
              : 'Vence';
      final raw =
          '${row['title'] ?? notificationKinds[row['kind']] ?? 'Compromiso'}'
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
      final name = String.fromCharCodes(raw.runes.take(64));
      final amount = row['amount'] == null
          ? ''
          : ' · ${formatMoneyCents(moneyCents(row['amount']), '${row['currency']}')}';
      lines.add(
        '$name$amount · $label ${shortNotificationDate(row['due_date'])}',
      );
    }
    if (rows.length > 3)
      lines.add('+${rows.length - 3} más. Abre para revisar.');
  } else {
    lines.add('Abre Mi Billete para ver conceptos, fechas y montos.');
  }
  return (
    title:
        'Mi Billete · ${rows.length} ${rows.length == 1 ? 'pendiente' : 'pendientes'}',
    body: lines.join('\n'),
    total: rows.length,
  );
}

String pushFailureMessage(Object? code) => switch ('$code') {
  'provider_auth' =>
    'El proveedor rechazó las credenciales. Revisa que las claves Web Push del servidor y la web coincidan.',
  'subscription_expired' || 'invalid_token' =>
    'Este navegador dejó de aceptar avisos. Desvincúlalo y vuelve a activarlo.',
  'provider_busy' =>
    'El proveedor está ocupado. El envío queda para reintentar.',
  'provider_unavailable' ||
  'network' ||
  'retry' => 'No se pudo contactar al proveedor. El envío puede reintentarse.',
  'invalid_subscription' =>
    'La suscripción del navegador no es válida. Desvincúlalo y vuelve a activarlo.',
  _ =>
    'El aviso no pudo enviarse. Revisa permisos y el estado del servicio antes de repetir la prueba.',
};
String pushTestMessage(Map<String, dynamic> row) => switch ('${row['state']}') {
  'sent' =>
    'El proveedor aceptó la prueba. Comprueba que apareció en tu dispositivo; esto no confirma que la hayas recibido.',
  'pending' || 'processing' =>
    'La prueba está pendiente de envío o reintento. No hace falta pulsar otra vez.',
  'cancelled' => 'La prueba se canceló porque cambió el navegador o la sesión.',
  'failed'
      when const {
        'provider_busy',
        'provider_unavailable',
        'network',
        'retry',
      }.contains(row['error_code']) =>
    'El envío terminó sin completarse. Revisa la conexión o el servicio antes de solicitar otra prueba.',
  _ => pushFailureMessage(row['error_code']),
};

const notificationAmountLabels = <String, String>{
  'card_due': 'Saldo del corte',
  'debt': 'Capital pendiente',
  'installment': 'Pendiente de cuota',
  'receivable': 'Capital por cobrar',
  'service': 'Monto previsto',
};
