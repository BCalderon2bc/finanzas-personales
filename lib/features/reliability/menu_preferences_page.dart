import '../../widgets/responsive_app_bar.dart';
import 'package:flutter/material.dart';
import '../../data/productivity_repository.dart';
import '../dashboard/menu_structure.dart';
import '../help/app_help.dart';

class MenuPreferencesPage extends StatefulWidget {
  const MenuPreferencesPage({super.key});
  @override
  State<MenuPreferencesPage> createState() => _MenuPreferencesPageState();
}

class _MenuPreferencesPageState extends State<MenuPreferencesPage> {
  Set<String> hidden = {};
  bool busy = true, saving = false;
  String? error, loadedOwner;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final uid = productivityUser();
      final p = await loadPersonalPreferences();
      if (mounted)
        setState(() {
          loadedOwner = uid;
          hidden = {for (final x in p['menu_hidden'] as List? ?? []) '$x'};
          busy = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      if (loadedOwner == null)
        throw StateError('Carga tus preferencias primero.');
      checkProductivityUser(loadedOwner!);
      await savePersonalPreferences({'menu_hidden': hidden.toList()});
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
      topic: 'menu_preferences',
      ready: !busy && !saving && error == null,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: const GuideAnchor(
            id: 'title',
            child: Text('Personalizar menú'),
          ),
          actions: const [AppHelpButton(topic: 'menu_preferences')],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 750),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Muestra solo las opciones que usas. Ocultarlas no elimina datos, no cambia cálculos ni permisos y no bloquea otros accesos. Configuración siempre permanece disponible para restaurarlas.',
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) ...[
                  Text(error!),
                  TextButton(
                    onPressed: saving ? null : load,
                    child: const Text('Reintentar'),
                  ),
                ],
                if (!busy && error == null) ...[
                  GuideAnchor(
                    id: 'modules',
                    child: Column(
                      children: [
                        for (final g in mainMenuGroups.where(
                          (g) => g.id != 'settings',
                        ))
                          Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    g.title,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                                for (final d in g.destinations)
                                  CheckboxListTile(
                                    title: Text(menuLabels[d]!),
                                    value: !hidden.contains(d.name),
                                    onChanged: saving
                                        ? null
                                        : (v) => setState(() {
                                            if (v == true)
                                              hidden.remove(d.name);
                                            else
                                              hidden.add(d.name);
                                          }),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: saving
                        ? null
                        : () => setState(() => hidden.clear()),
                    child: const Text('Mostrar todas las opciones'),
                  ),
                  GuideAnchor(
                    id: 'save',
                    child: FilledButton(
                      onPressed: saving ? null : save,
                      child: Text(saving ? 'Guardando…' : 'Guardar menú'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
