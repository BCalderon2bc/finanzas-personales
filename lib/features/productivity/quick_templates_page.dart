import '../../core/design_tokens.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../transactions/transaction_form_dialog.dart';

class QuickTemplatesPage extends StatefulWidget {
  const QuickTemplatesPage({
    super.key,
    required this.accounts,
    required this.categories,
  });
  final List<Map<String, dynamic>> accounts, categories;
  @override
  State<QuickTemplatesPage> createState() => _QuickTemplatesPageState();
}

class _QuickTemplatesPageState extends State<QuickTemplatesPage> {
  List<Map<String, dynamic>> rows = [];
  bool busy = true, saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final uid = productivityUser();
      final items = await supabase
          .from('app_quick_templates')
          .select()
          .eq('user_id', uid)
          .order('name')
          .limit(200);
      checkProductivityUser(uid);
      if (mounted)
        setState(() {
          rows = items;
          busy = false;
          error = null;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> edit([Map<String, dynamic>? row]) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => TransactionFormDialog(
        accounts: widget.accounts,
        categories: widget.categories,
        templateMode: true,
        initialDraft: row,
      ),
    );
    if (data == null || !mounted) return;
    if (!['income', 'expense'].contains(data['transaction_type'])) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Las plantillas admiten ingresos y gastos.'),
        ),
      );
      return;
    }
    final name = TextEditingController(
      text: '${row?['name'] ?? data['description'] ?? ''}',
    );
    final label = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nombre de la plantilla'),
        content: TextField(
          controller: name,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Ejemplo: Almuerzo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isNotEmpty)
                Navigator.pop(c, name.text.trim());
            },
            child: const Text('Guardar plantilla'),
          ),
        ],
      ),
    );
    name.dispose();
    if (label == null || !mounted) return;
    setState(() => saving = true);
    try {
      final uid = productivityUser();
      final values = {
        'user_id': uid,
        'name': label,
        for (final key in [
          'account_id',
          'category_id',
          'transaction_type',
          'amount',
          'description',
        ])
          key: data[key],
      };
      if (row == null)
        await supabase.from('app_quick_templates').insert(values);
      else
        await supabase
            .from('app_quick_templates')
            .update(values)
            .eq('user_id', uid)
            .eq('id', row['id']);
      checkProductivityUser(uid);
      await load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> remove(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar plantilla'),
        content: Text(
          '${row['name']}\nLos movimientos ya registrados se conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => saving = true);
    try {
      final uid = productivityUser();
      await supabase
          .from('app_quick_templates')
          .delete()
          .eq('id', row['id'])
          .eq('user_id', uid);
      checkProductivityUser(uid);
      await load();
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
  Widget build(BuildContext context) => GuideScope(
    topic: 'quick_templates',
    ready: !busy && !saving,
    child: Scaffold(
      appBar: AppBar(
        title: GuideAnchor(id: 'title', child: const Text('Registro rápido')),
        actions: const [AppHelpButton(topic: 'quick_templates')],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: saving || widget.accounts.isEmpty ? null : () => edit(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva plantilla'),
      ),
      body: GuideAnchor(
        id: 'overview',
        child: busy
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.md,
                  AppSpace.md,
                  AppSpace.md,
                  100,
                ),
                children: [
                  const Text(
                    'Elige una plantilla para abrir un movimiento con los datos precargados. Revisa el importe y confirma Guardar; elegirla no mueve dinero.',
                  ),
                  if (error != null)
                    ListTile(
                      title: Text(error!),
                      trailing: IconButton(
                        onPressed: load,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  if (widget.accounts.isEmpty)
                    const ListTile(
                      title: Text(
                        'Primero crea una cuenta activa en Cuentas y efectivo.',
                      ),
                    ),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpace.lg),
                      child: Text(
                        'Todavía no tienes plantillas. Crea una con tu cuenta, categoría, importe y descripción frecuentes.',
                      ),
                    ),
                  for (final row in rows)
                    Card(
                      child: ListTile(
                        title: Text('${row['name']}'),
                        subtitle: Text(
                          '${{'income': 'Ingreso', 'expense': 'Gasto', 'deposit': 'Depósito', 'withdrawal': 'Retiro'}[row['transaction_type']]} · ${row['description'] ?? ''}',
                        ),
                        onTap: saving
                            ? null
                            : () {
                                final valid = widget.accounts.any(
                                  (a) =>
                                      a['id'] == row['account_id'] &&
                                      a['is_active'] != false,
                                );
                                if (!valid) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Edita la plantilla y elige una cuenta activa.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                Navigator.pop(context, {
                                  ...row,
                                  'category_id':
                                      widget.categories.any(
                                        (c) =>
                                            c['id'] == row['category_id'] &&
                                            c['is_active'] != false,
                                      )
                                      ? row['category_id']
                                      : null,
                                });
                              },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Editar plantilla',
                              onPressed: saving ? null : () => edit(row),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Eliminar plantilla',
                              onPressed: saving ? null : () => remove(row),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (rows.length == 200)
                    const Text(
                      'Se muestran las primeras 200 plantillas. Elimina las que ya no uses.',
                    ),
                ],
              ),
      ),
    ),
  );
}
