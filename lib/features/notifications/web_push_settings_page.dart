import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../services/web_push/web_push_service.dart';
import 'push_inbox_page.dart';

class WebPushSettingsPage extends StatefulWidget {
  const WebPushSettingsPage({super.key});
  @override
  State<WebPushSettingsPage> createState() => _WebPushSettingsPageState();
}

class _WebPushSettingsPageState extends State<WebPushSettingsPage> {
  final zone = TextEditingController(text: 'America/Managua');
  bool loading = true, busy = false, enabled = false, hide = true;
  int hour = 9;
  Map<String, dynamic> state = {};
  String? error;
  final push = WebPushService.instance;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    zone.dispose();
    super.dispose();
  }

  Future<void> load() async {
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
      if (!mounted) return;
      final row = values[1] as Map?;
      setState(() {
        state = values[0] as Map<String, dynamic>;
        enabled = row?['enabled'] == true;
        hide = row?['hide_amounts'] != false;
        hour = (row?['send_hour'] as num?)?.toInt() ?? 9;
        zone.text = '${row?['timezone'] ?? 'America/Managua'}';
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      if (mounted) {
        await load();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Configuración actualizada.')),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notificaciones web')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Recibe un resumen diario de los vencimientos pendientes.'),
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          ListTile(
            title: Text(error!),
            trailing: IconButton(
              onPressed: load,
              icon: const Icon(Icons.refresh),
            ),
          ),
        if (state['supported'] != true && !loading)
          const Text(
            'Disponible solo en una web HTTPS y un navegador compatible. Las versiones nativas se configurarán después.',
          ),
        if (state['configured'] != true && !loading)
          const Text(
            'Falta activar el envío: configura las claves Web Push, la función y el horario de Supabase siguiendo las instrucciones del paquete.',
          ),
        const SizedBox(height: 16),
        Text(
          'Permiso del navegador: ${state['permission'] ?? 'por consultar'}',
        ),
        if (state['supported'] == true)
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () =>
                      run(state['enabled'] == true ? push.detach : push.enable),
            icon: const Icon(Icons.notifications_outlined),
            label: Text(
              state['enabled'] == true
                  ? 'Desvincular este navegador'
                  : 'Activar este navegador',
            ),
          ),
        const Divider(height: 32),
        SwitchListTile(
          value: enabled,
          onChanged: busy ? null : (v) => setState(() => enabled = v),
          title: const Text('Enviar recordatorios a mis navegadores activados'),
        ),
        DropdownButtonFormField<int>(
          key: ValueKey(hour),
          initialValue: hour,
          decoration: const InputDecoration(
            labelText: 'Hora del resumen diario',
          ),
          items: [
            for (var i = 0; i < 24; i++)
              DropdownMenuItem(
                value: i,
                child: Text('${i.toString().padLeft(2, '0')}:00'),
              ),
          ],
          onChanged: busy ? null : (v) => setState(() => hour = v!),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: zone,
          enabled: !busy,
          decoration: const InputDecoration(
            labelText: 'Zona horaria',
            helperText: 'Ejemplo: America/Managua. Se valida al guardar.',
          ),
        ),
        SwitchListTile(
          value: hide,
          onChanged: busy ? null : (v) => setState(() => hide = v),
          title: const Text('Ocultar nombres y montos en el aviso'),
          subtitle: const Text('Recomendado para la pantalla bloqueada.'),
        ),
        FilledButton(
          onPressed: busy || loading
              ? null
              : () => run(() async {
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
                }),
          child: const Text('Guardar horario y privacidad'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: busy || state['enabled'] != true
              ? null
              : () => run(push.test),
          child: const Text('Enviar notificación de prueba'),
        ),
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PushInboxPage()),
          ),
          child: const Text('Ver recordatorios pendientes'),
        ),
        const Text(
          'Los tipos de aviso y la anticipación se eligen en Inicio y recordatorios. Para recibirlos deben estar activados allí y aquí. El navegador y el sistema pueden limitar la entrega si están completamente cerrados o sin conexión.',
        ),
      ],
    ),
  );
}
