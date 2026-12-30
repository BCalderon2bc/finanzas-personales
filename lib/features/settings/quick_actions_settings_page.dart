import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../data/quick_actions_logic.dart';
import '../../data/productivity_repository.dart';
import '../../widgets/responsive_app_bar.dart';
import '../dashboard/home_quick_actions.dart' show quickActionIcon;
import '../help/app_help.dart';

class QuickActionsSettingsPage extends StatefulWidget {
  const QuickActionsSettingsPage({super.key});
  @override
  State<QuickActionsSettingsPage> createState() =>
      _QuickActionsSettingsPageState();
}

class _QuickActionsSettingsPageState extends State<QuickActionsSettingsPage> {
  late final String owner;
  List<String> order = orderedQuickActions(null);
  Set<String> hidden = hiddenQuickActions(null);
  bool loading = true, saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    owner = productivityUser();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      checkProductivityUser(owner);
      final p = await loadPersonalPreferences();
      checkProductivityUser(owner);
      if (mounted)
        setState(() {
          order = orderedQuickActions(p['quick_actions_order']);
          hidden = hiddenQuickActions(p['quick_actions_hidden']);
          loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error =
              'No se pudieron cargar los accesos. Revisa tu sesión y vuelve a intentar.';
        });
    }
  }

  Future<void> save() async {
    if (saving || loading || error != null) return;
    setState(() => saving = true);
    try {
      checkProductivityUser(owner);
      await savePersonalPreferences({
        'quick_actions_order': order,
        'quick_actions_hidden': hidden.toList(),
      });
      checkProductivityUser(owner);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudieron guardar los accesos. Revisa que el SQL esté instalado.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void move(int from, int to) {
    if (saving) return;
    setState(() {
      final id = order.removeAt(from);
      order.insert(to, id);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: GuideScope(
      topic: 'quick_actions',
      ready: !loading && !saving && error == null,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: const GuideAnchor(id: 'title', child: Text('Accesos rápidos')),
          actions: const [AppHelpButton(topic: 'quick_actions')],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: GuideAnchor(
              id: 'save',
              child: FilledButton.icon(
                onPressed: loading || saving || error != null ? null : save,
                icon: const Icon(Icons.save_outlined),
                label: Text(saving ? 'Guardando…' : 'Guardar accesos'),
              ),
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(error!),
                      TextButton(
                        onPressed: load,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      GuideAnchor(
                        id: 'overview',
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${order.length - hidden.length} accesos visibles',
                                style: const TextStyle(
                                  fontSize: AppType.section,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text(
                                'Marca los que quieras en Inicio. Arrastra para ordenar o elige una posición. Para mover el bloque completo usa Personalizar Inicio.',
                              ),
                              Wrap(
                                spacing: AppSpace.sm,
                                runSpacing: AppSpace.micro,
                                children: [
                                  TextButton(
                                    onPressed: saving
                                        ? null
                                        : () => setState(() => hidden.clear()),
                                    child: const Text('Mostrar todos'),
                                  ),
                                  TextButton(
                                    onPressed: saving
                                        ? null
                                        : () => setState(
                                            () => hidden = order.toSet(),
                                          ),
                                    child: const Text('Ocultar todos'),
                                  ),
                                  TextButton(
                                    onPressed: saving
                                        ? null
                                        : () => setState(() {
                                            order = orderedQuickActions(null);
                                            hidden = hiddenQuickActions(null);
                                          }),
                                    child: const Text('Restaurar iniciales'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: GuideAnchor(
                          id: 'order',
                          child: ReorderableListView.builder(
                            buildDefaultDragHandles: false,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.md,
                            ),
                            itemCount: order.length,
                            onReorder: (a, b) {
                              if (saving) return;
                              if (b > a) b--;
                              move(a, b);
                            },
                            itemBuilder: (context, index) {
                              final id = order[index];
                              return Card(
                                key: ValueKey(id),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: AppSpace.sm,
                                    vertical: AppSpace.sm,
                                  ),
                                  leading: Checkbox(
                                    value: !hidden.contains(id),
                                    onChanged: saving
                                        ? null
                                        : (value) => setState(() {
                                            if (value == true)
                                              hidden.remove(id);
                                            else
                                              hidden.add(id);
                                          }),
                                  ),
                                  title: Row(
                                    children: [
                                      Icon(quickActionIcon(id), size: 20),
                                      const SizedBox(width: AppSpace.sm),
                                      Expanded(
                                        child: Text(
                                          quickActionLabels[id]!,
                                          style: const TextStyle(
                                            fontSize: AppType.body,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: DropdownButton<int>(
                                    value: index,
                                    isExpanded: true,
                                    underline: const SizedBox.shrink(),
                                    items: [
                                      for (int i = 0; i < order.length; i++)
                                        DropdownMenuItem(
                                          value: i,
                                          child: Text(
                                            'Posición ${i + 1}${hidden.contains(id) ? ' · oculto' : ''}',
                                          ),
                                        ),
                                    ],
                                    onChanged: saving
                                        ? null
                                        : (value) {
                                            if (value != null)
                                              move(index, value);
                                          },
                                  ),
                                  trailing: ReorderableDragStartListener(
                                    index: index,
                                    enabled: !saving,
                                    child: const Padding(
                                      padding: EdgeInsets.all(AppSpace.sm),
                                      child: Icon(Icons.drag_handle),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}
