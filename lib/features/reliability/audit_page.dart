import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../help/app_help.dart';
import 'reliability_logic.dart';

class FinancialAuditPage extends StatefulWidget {
  const FinancialAuditPage({super.key, this.table, this.recordId});
  final String? table, recordId;
  @override
  State<FinancialAuditPage> createState() => _FinancialAuditPageState();
}

class _FinancialAuditPageState extends State<FinancialAuditPage> {
  List<ReviewRow> rows = [];
  String? error, filter, cursor;
  bool busy = false, more = true;
  int request = 0;
  @override
  void initState() {
    super.initState();
    filter = widget.table;
    load(reset: true);
  }

  @override
  void dispose() {
    request++;
    super.dispose();
  }

  Future<void> load({bool reset = false}) async {
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      if (reset) {
        rows = [];
        cursor = null;
        more = true;
      }
    });
    try {
      final uid = productivityUser();
      var q = supabase.from('app_financial_audit').select().eq('user_id', uid);
      if (filter != null) q = q.eq('table_name', filter!);
      if (widget.recordId != null) q = q.eq('record_id', widget.recordId!);
      if (cursor != null) q = q.lt('id', cursor!);
      final data = reviewRows(await q.order('id', ascending: false).limit(26));
      checkProductivityUser(uid);
      if (mounted && token == request)
        setState(() {
          rows.addAll(data.take(25));
          more = data.length > 25;
          cursor = rows.isEmpty ? null : '${rows.last['id']}';
          busy = false;
        });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'financial_audit',
    ready: !busy && error == null,
    child: Scaffold(
      appBar: AppBar(
        title: const GuideAnchor(
          id: 'title',
          child: Text('Historial de cambios'),
        ),
        actions: [
          const AppHelpButton(topic: 'financial_audit'),
          IconButton(
            onPressed: busy ? null : () => load(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              const Text(
                'Registra cambios desde que instalaste esta función. No reconstruye el pasado. Las correcciones y anulaciones conservan sus valores anteriores.',
              ),
              const Text(
                'Los cambios de cuentas compartidas conservan además su historial dentro de la cuenta. Esta vista muestra los registros de los que eres titular.',
              ),
              const SizedBox(height: AppSpace.md),
              if (widget.table == null)
                GuideAnchor(
                  id: 'filter',
                  child: DropdownButtonFormField<String>(
                    initialValue: filter ?? 'all',
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Módulo'),
                    items: [
                      const DropdownMenuItem(
                        value: 'all',
                        child: Text('Todos'),
                      ),
                      for (final e in auditTables.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: busy
                        ? null
                        : (v) {
                            filter = v == 'all' ? null : v;
                            load(reset: true);
                          },
                  ),
                ),
              if (busy) const LinearProgressIndicator(),
              if (error != null) Text(error!),
              GuideAnchor(
                id: 'entries',
                child: Column(
                  children: [
                    if (rows.isEmpty && !busy && error == null)
                      const Padding(
                        padding: EdgeInsets.all(AppSpace.lg),
                        child: Text(
                          'Todavía no hay cambios registrados para esta selección.',
                        ),
                      ),
                    for (final r in rows)
                      Card(
                        child: ExpansionTile(
                          title: Text(
                            '${switch (r['operation']) {
                              'INSERT' => 'Creado',
                              'DELETE' => 'Eliminado',
                              _ => 'Modificado',
                            }} · ${auditTables[r['table_name']] ?? r['table_name']}',
                          ),
                          subtitle: Text(
                            '${reviewStamp(r['changed_at'])}\n${r['actor_id'] == supabase.auth.currentUser?.id
                                ? 'Por ti'
                                : r['actor_id'] == null
                                ? 'Proceso del sistema'
                                : 'Otro usuario autorizado'}',
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(AppSpace.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SelectableText('Registro: ${r['record_id']}'),
                                  for (final k in changedAuditFields(r))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppSpace.sm,
                                      ),
                                      child: Text(
                                        '${auditFields[k] ?? k}\nAntes: ${(r['before_data'] as Map?)?[k] ?? '—'}\nDespués: ${(r['after_data'] as Map?)?[k] ?? '—'}',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (more)
                OutlinedButton(
                  onPressed: busy ? null : () => load(),
                  child: const Text('Cargar siguientes 25'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
