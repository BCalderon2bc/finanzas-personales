import 'package:flutter/material.dart';
import '../../data/productivity_repository.dart';
import '../../core/supabase_client.dart';

class PersonalPreferencesPage extends StatefulWidget {
  const PersonalPreferencesPage({super.key});
  @override
  State<PersonalPreferencesPage> createState() =>
      _PersonalPreferencesPageState();
}

class _PersonalPreferencesPageState extends State<PersonalPreferencesPage> {
  bool busy = true, saving = false, enabled = true, overdue = true;
  int days = 7;
  String? error;
  List<String> order = homeSections.keys.toList();
  Set<String> hidden = {}, kinds = reminderKinds.keys.toSet();
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final p = await loadPersonalPreferences();
      if (!mounted) return;
      setState(() {
        order = orderedHome(p['dashboard_order']);
        hidden = {for (final e in p['dashboard_hidden'] ?? []) '$e'};
        kinds = {
          for (final e in p['reminder_kinds'] ?? reminderKinds.keys) '$e',
        };
        enabled = p['reminders_enabled'] != false;
        overdue = p['include_overdue'] != false;
        days = (p['reminder_days'] as num?)?.toInt() ?? 7;
        busy = false;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await savePersonalPreferences({
        'dashboard_order': order,
        'dashboard_hidden': hidden.toList(),
        'reminders_enabled': enabled,
        'reminder_days': days,
        'reminder_kinds': kinds.toList(),
        'include_overdue': overdue,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Inicio y recordatorios')),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(child: Text(error!))
          : ListView(
              padding: EdgeInsets.symmetric(
                horizontal: ((MediaQuery.sizeOf(context).width - 800) / 2)
                    .clamp(20, 1000)
                    .toDouble(),
                vertical: 20,
              ),
              children: [
                const Text(
                  'Personalizar Inicio',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),
                const Text(
                  'Arrastra para ordenar. Desmarca lo que quieras ocultar. Cada gráfica conserva su filtro.',
                ),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: order.length,
                  onReorder: saving
                      ? (_, __) {}
                      : (a, b) => setState(() {
                          if (b > a) b--;
                          order.insert(b, order.removeAt(a));
                        }),
                  itemBuilder: (context, index) {
                    final id = order[index];
                    return CheckboxListTile(
                      key: ValueKey(id),
                      title: Padding(
                        padding: const EdgeInsets.only(right: 32),
                        child: Text(homeSections[id]!),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      value: !hidden.contains(id),
                      onChanged: saving
                          ? null
                          : (v) => setState(() {
                              if (v == true)
                                hidden.remove(id);
                              else
                                hidden.add(id);
                            }),
                    );
                  },
                ),
                const Divider(height: 32),
                SwitchListTile(
                  title: const Text('Recordatorios dentro de la app'),
                  subtitle: const Text(
                    'Los tipos y la anticipación también se usan si activas Notificaciones web en Configuraciones.',
                  ),
                  value: enabled,
                  onChanged: saving ? null : (v) => setState(() => enabled = v),
                ),
                if (enabled) ...[
                  Text('Anticipación: $days días'),
                  Slider(
                    value: days.toDouble(),
                    min: 0,
                    max: 30,
                    divisions: 30,
                    label: '$days días',
                    onChanged: saving
                        ? null
                        : (v) => setState(() => days = v.round()),
                  ),
                  CheckboxListTile(
                    title: const Text(
                      'Incluir vencidos de los últimos 30 días',
                    ),
                    value: overdue,
                    onChanged: saving
                        ? null
                        : (v) => setState(() => overdue = v == true),
                  ),
                  for (final e in reminderKinds.entries)
                    CheckboxListTile(
                      title: Text(e.value),
                      value: kinds.contains(e.key),
                      onChanged: saving
                          ? null
                          : (v) => setState(() {
                              if (v == true)
                                kinds.add(e.key);
                              else
                                kinds.remove(e.key);
                            }),
                    ),
                ],
                TextButton(
                  onPressed: saving
                      ? null
                      : () async {
                          try {
                            final uid = productivityUser();
                            await supabase
                                .from('app_reminder_dismissals')
                                .delete()
                                .eq('user_id', uid);
                            checkProductivityUser(uid);
                            if (mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Los avisos descartados volverán a evaluarse al actualizar Inicio.',
                                  ),
                                ),
                              );
                          } catch (e) {
                            if (mounted)
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(SnackBar(content: Text('$e')));
                          }
                        },
                  child: const Text('Restaurar avisos descartados'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(saving ? 'Guardando…' : 'Guardar preferencias'),
                ),
              ],
            ),
    ),
  );
}
