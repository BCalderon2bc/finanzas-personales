import '../../core/design_tokens.dart';
import '../../widgets/responsive_app_bar.dart';
import '../help/app_help.dart';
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
        hidden = hiddenHome(p);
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
    child: GuideScope(
      topic: 'personal_home',
      ready: !busy && !saving && error == null,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: GuideAnchor(
            id: 'title',
            child: const Text('Inicio y recordatorios'),
          ),
          actions: const [AppHelpButton(topic: 'personal_home')],
        ),
        body: GuideAnchor(
          id: 'overview',
          child: busy
              ? const Center(child: CircularProgressIndicator())
              : error != null
              ? Center(child: Text(error!))
              : ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: ((MediaQuery.sizeOf(context).width - 800) / 2)
                        .clamp(20, 1000)
                        .toDouble(),
                    vertical: AppSpace.lg,
                  ),
                  children: [
                    const Text(
                      'Personalizar Inicio',
                      style: TextStyle(
                        fontSize: AppType.section,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'Arrastra o elige la posición de cada sección. Desmarca lo que quieras ocultar. Cada gráfica conserva su filtro.',
                    ),
                    GuideAnchor(
                      id: 'order',
                      child: ReorderableListView.builder(
                        shrinkWrap: true,
                        buildDefaultDragHandles: false,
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
                            title: Text(homeSections[id]!),
                            subtitle: DropdownButton<int>(
                              value: index,
                              isExpanded: true,
                              underline: const SizedBox.shrink(),
                              items: [
                                for (var i = 0; i < order.length; i++)
                                  DropdownMenuItem(
                                    value: i,
                                    child: Text(
                                      'Posición ${i + 1} de ${order.length}',
                                    ),
                                  ),
                              ],
                              onChanged: saving
                                  ? null
                                  : (position) {
                                      if (position == null || position == index)
                                        return;
                                      setState(() {
                                        final item = order.removeAt(index);
                                        order.insert(position, item);
                                      });
                                    },
                            ),
                            secondary: saving
                                ? const Icon(Icons.drag_handle)
                                : ReorderableDragStartListener(
                                    index: index,
                                    child: const Padding(
                                      padding: EdgeInsets.all(AppSpace.sm),
                                      child: Icon(Icons.drag_handle),
                                    ),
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
                    ),
                    const Divider(height: 32),
                    GuideAnchor(
                      id: 'reminder_options',
                      child: SwitchListTile(
                        title: const Text('Recordatorios dentro de la app'),
                        subtitle: const Text(
                          'Los tipos y la anticipación también se usan si activas Notificaciones web en Configuraciones.',
                        ),
                        value: enabled,
                        onChanged: saving
                            ? null
                            : (v) => setState(() => enabled = v),
                      ),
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
                    const SizedBox(height: AppSpace.md),
                    GuideAnchor(
                      id: 'save',
                      child: FilledButton(
                        onPressed: saving ? null : save,
                        child: Text(
                          saving ? 'Guardando…' : 'Guardar preferencias',
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ),
  );
}
