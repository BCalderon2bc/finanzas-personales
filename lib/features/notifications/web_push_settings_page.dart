import '../../core/design_tokens.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../services/web_push/web_push_service.dart';
import '../productivity/personal_preferences_page.dart';
import 'notification_digest.dart';
import 'push_inbox_page.dart';

class WebPushSettingsPage extends StatefulWidget {
  const WebPushSettingsPage({super.key});
  @override
  State<WebPushSettingsPage> createState() => _WebPushSettingsPageState();
}

class _WebPushSettingsPageState extends State<WebPushSettingsPage> {
  final zone = TextEditingController(text: 'America/Managua');
  final push = WebPushService.instance;
  bool loading = true, busy = false, enabled = false, hide = true;
  int hour = 9, request = 0;
  Map<String, dynamic> browser = {}, meta = {};
  String? error, notice;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    request++;
    zone.dispose();
    super.dispose();
  }

  String friendly(Object e) {
    if (e is PostgrestException) {
      if (e.code == 'PGRST202' || e.code == '42883')
        return 'Falta instalar la actualización SQL de notificaciones. Tus claves y el cron se conservan.';
      return e.message;
    }
    if (e is FunctionException)
      return 'No se pudo consultar el envío. Revisa que la función web-push-dispatch esté actualizada y vuelve a revisar el diagnóstico.';
    return '$e'.replaceFirst('Bad state: ', '');
  }

  Future<void> load() async {
    final token = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final uid = productivityUser();
      final values = await Future.wait<Object?>([
        push.status(),
        supabase
            .from('app_push_settings')
            .select()
            .eq('user_id', uid)
            .maybeSingle(),
      ]);
      checkProductivityUser(uid);
      if (!mounted || token != request) return;
      final settings = values[1] as Map?;
      setState(() {
        browser = values[0] as Map<String, dynamic>;
        enabled = settings?['enabled'] == true;
        hide = settings?['hide_amounts'] != false;
        hour = (settings?['send_hour'] as num?)?.toInt() ?? 9;
        zone.text = '${settings?['timezone'] ?? 'America/Managua'}';
      });
      await refreshStatus(token: token);
    } catch (e) {
      if (mounted && token == request) setState(() => error = friendly(e));
    } finally {
      if (mounted && token == request) setState(() => loading = false);
    }
  }

  Future<void> refreshStatus({int? token}) async {
    final uid = productivityUser();
    final state = await push.status();
    final data = await push.details(
      device: state['owner'] == uid ? state['id'] as String? : null,
    );
    checkProductivityUser(uid);
    if (!mounted || (token != null && token != request)) return;
    setState(() {
      browser = state;
      meta = data;
      error = null;
    });
  }

  Future<void> perform(Future<String> Function() action) async {
    if (busy || loading) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      final message = await action();
      if (mounted) setState(() => notice = message);
    } catch (e) {
      if (mounted) setState(() => notice = friendly(e));
    } finally {
      try {
        await refreshStatus();
      } catch (e) {
        if (mounted) setState(() => error = friendly(e));
      }
      if (mounted) setState(() => busy = false);
    }
  }

  List<Map<String, dynamic>> get rows => [
    for (final r in meta['reminders'] as List? ?? const [])
      Map<String, dynamic>.from(r as Map),
  ];
  Map<String, dynamic> get preferences =>
      Map<String, dynamic>.from(meta['preferences'] as Map? ?? const {});
  DateTime get today => notificationDate(meta['local_date']) ?? DateTime.now();
  String quotaText() {
    final remaining = (meta['tests_remaining'] as num?)?.toInt();
    if (remaining == null)
      return 'Hasta 3 intentos por hora, aunque no lleguen.';
    if (remaining > 0)
      return '$remaining de 3 intentos disponibles en la última hora.';
    final date = DateTime.tryParse('${meta['next_test_at']}')?.toLocal();
    return date == null
        ? 'Ya usaste los 3 intentos. Espera antes de volver a probar.'
        : 'Podrás volver a probar desde las ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')} (hora de este dispositivo). Después pulsa Actualizar estado.';
  }

  String testTime(Map row) {
    final date = DateTime.tryParse('${row['created_at']}')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Widget section(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpace.md),
          ...children,
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final active = browser['enabled'] == true && meta['device_active'] != false;
    final sample = rows.isEmpty;
    final previewRows = sample
        ? <Map<String, dynamic>>[
            {
              'key': 'example',
              'kind': 'service',
              'title': 'Servicio de ejemplo',
              'amount': '25.005',
              'currency': 'USD',
              'due_date':
                  '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
            },
          ]
        : rows;
    final preview = buildNotificationDigest(previewRows, today, hide: hide);
    final prefs = preferences;
    final selected = [
      for (final kind
          in prefs['kinds'] as List? ?? notificationKinds.keys.toList())
        if (notificationKinds.containsKey(kind)) notificationKinds[kind]!,
    ];
    final tests = meta['recent_tests'] as List? ?? const [];
    return GuideScope(
      topic: 'notifications',
      ready: !loading && !busy && error == null,
      child: Scaffold(
        appBar: AppBar(
          title: const GuideAnchor(
            id: 'title',
            child: Text('Notificaciones web'),
          ),
          actions: [
            const AppHelpButton(topic: 'notifications'),
            IconButton(
              tooltip: 'Actualizar estado',
              onPressed: busy || loading
                  ? null
                  : () => perform(() async {
                      return 'Estado actualizado.';
                    }),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(AppSpace.md),
              children: [
                const Text(
                  'Un resumen al día, con lo que sigue pendiente. Elige cuánto detalle mostrar fuera de la app.',
                ),
                if (loading || busy) const LinearProgressIndicator(),
                if (error != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(error!),
                      trailing: IconButton(
                        onPressed: busy ? null : load,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  ),
                if (notice != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: SelectableText(notice!),
                    ),
                  ),
                section('1. Este navegador', [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      active
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                    ),
                    title: Text(
                      active ? 'Navegador vinculado' : 'Navegador sin activar',
                    ),
                    subtitle: Text(
                      browser['permission'] == 'denied'
                          ? 'Permiso bloqueado. Cámbialo desde los permisos del sitio en el navegador.'
                          : browser['configured'] != true
                          ? 'Falta publicar la clave pública de avisos.'
                          : browser['supported'] != true
                          ? 'Este navegador no admite avisos web. Usa la web HTTPS en uno compatible.'
                          : 'Permiso: ${browser['permission'] == 'granted' ? 'permitido' : 'por solicitar'}.',
                    ),
                  ),
                  if (browser['supported'] == true)
                    GuideAnchor(
                      id: 'browser',
                      child: OutlinedButton.icon(
                        onPressed: busy || loading
                            ? null
                            : () => perform(() async {
                                if (browser['enabled'] == true) {
                                  await push.detach();
                                  return 'Navegador desvinculado. Puedes activarlo de nuevo cuando quieras.';
                                }
                                await push.enable();
                                return 'Navegador vinculado. Guarda el horario y comprueba que el envío esté activado.';
                              }),
                        icon: const Icon(Icons.notifications_outlined),
                        label: Text(
                          browser['enabled'] == true
                              ? 'Desvincular este navegador'
                              : 'Activar este navegador',
                        ),
                      ),
                    ),
                  if (browser['enabled'] == true &&
                      meta['device_active'] == false)
                    const Text(
                      'La suscripción ya no está activa en el servicio. Desvincula y vuelve a activar este navegador.',
                    ),
                ]),
                section('2. Tu resumen diario', [
                  GuideAnchor(
                    id: 'delivery',
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: enabled,
                      onChanged: busy || loading
                          ? null
                          : (v) => setState(() => enabled = v),
                      title: const Text('Enviar mi resumen diario'),
                      subtitle: const Text(
                        'Solo se envía si hay compromisos pendientes con tus filtros.',
                      ),
                    ),
                  ),
                  GuideAnchor(
                    id: 'hour',
                    child: DropdownButtonFormField<int>(
                      key: ValueKey(hour),
                      initialValue: hour,
                      decoration: const InputDecoration(
                        labelText: 'Hora del resumen',
                      ),
                      items: [
                        for (var i = 0; i < 24; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text('${i.toString().padLeft(2, '0')}:00'),
                          ),
                      ],
                      onChanged: busy || loading
                          ? null
                          : (v) => setState(() => hour = v!),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  GuideAnchor(
                    id: 'timezone',
                    child: TextField(
                      controller: zone,
                      enabled: !busy && !loading,
                      decoration: const InputDecoration(
                        labelText: 'Zona horaria',
                        helperText: 'Nicaragua: America/Managua',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  const Text(
                    'Se revisa cada 15 minutos durante la hora elegida. No es una alarma exacta al minuto.',
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'Incluye: ${selected.isEmpty ? 'ningún tipo seleccionado' : selected.join(', ')}.',
                  ),
                  Text(
                    'Anticipación: ${prefs['days'] ?? 7} días${prefs['overdue'] == true ? ' · incluye vencidos' : ''}.',
                  ),
                  if (prefs['enabled'] == false)
                    const Text(
                      'Los recordatorios están desactivados en Inicio y recordatorios. Actívalos allí para que haya avisos elegibles.',
                    ),
                  TextButton(
                    onPressed: busy || loading
                        ? null
                        : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PersonalPreferencesPage(),
                              ),
                            );
                            if (mounted)
                              await perform(() async {
                                return 'Tipos y anticipación actualizados.';
                              });
                          },
                    child: const Text('Elegir tipos y anticipación'),
                  ),
                ]),
                section('3. Contenido y privacidad', [
                  GuideAnchor(
                    id: 'privacy',
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: !hide,
                      onChanged: busy || loading
                          ? null
                          : (v) => setState(() => hide = !v),
                      title: const Text('Mostrar conceptos, montos y fechas'),
                      subtitle: const Text(
                        'Si lo desactivas, el aviso muestra solo cantidades por tipo y urgencia, sin nombres ni montos.',
                      ),
                    ),
                  ),
                  Text(
                    sample
                        ? 'Vista previa de ejemplo · no hay pendientes para mostrar'
                        : 'Vista previa con tus pendientes actuales',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preview.title,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Text(preview.body),
                        ],
                      ),
                    ),
                  ),
                  const Text(
                    'El aviso muestra hasta 3 conceptos; al abrirlo verás la lista disponible, agrupada por vencimiento. No se suman deudas y cuotas en un único total para evitar duplicar compromisos.',
                  ),
                  const SizedBox(height: AppSpace.md),
                  GuideAnchor(
                    id: 'save',
                    child: FilledButton(
                      onPressed: busy || loading
                          ? null
                          : () => perform(() async {
                              final uid = productivityUser();
                              await supabase.rpc(
                                'app_save_push_settings_v1',
                                params: {
                                  'p_enabled': enabled,
                                  'p_hour': hour,
                                  'p_timezone': zone.text.trim(),
                                  'p_hide': hide,
                                },
                              );
                              checkProductivityUser(uid);
                              return 'Resumen diario guardado.';
                            }),
                      child: const Text('Guardar resumen y privacidad'),
                    ),
                  ),
                ]),
                section('4. Prueba y diagnóstico', [
                  Text(quotaText()),
                  const SizedBox(height: AppSpace.sm),
                  GuideAnchor(
                    id: 'test',
                    child: OutlinedButton(
                      onPressed:
                          busy ||
                              loading ||
                              !active ||
                              meta['tests_remaining'] == 0 ||
                              error != null
                          ? null
                          : () => perform(() async {
                              final result = await push.test();
                              return pushTestMessage(result);
                            }),
                      child: const Text('Enviar una prueba a este navegador'),
                    ),
                  ),
                  const Text(
                    'La prueba comprueba el envío, no utiliza tus montos. Que el proveedor la acepte no confirma que el dispositivo la haya mostrado.',
                  ),
                  if (tests.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'Última prueba (${testTime(tests.first as Map)}): ${pushTestMessage(Map<String, dynamic>.from(tests.first as Map))}',
                    ),
                  ],
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PushInboxPage()),
                    ),
                    child: const Text('Ver y filtrar mis pendientes'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
