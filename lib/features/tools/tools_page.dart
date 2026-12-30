import '../../core/design_tokens.dart';
import '../../widgets/responsive_app_bar.dart';
import '../transactions/transactions_page.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../help/app_help.dart';
import '../statistics/line_evolution_charts.dart';
import '../statistics/line_evolution_repository.dart';
import 'tools_repository.dart';
import 'import_page.dart';
import 'queue_page.dart';
import 'backup_page.dart';
import 'networth_page.dart';

const toolTitles = {
  'import': 'Importar movimientos',
  'rule': 'Reglas de categoría',
  'split': 'Compra con varias categorías',
  'backup': 'Respaldar y restaurar',
  'networth': 'Patrimonio histórico',
  'envelope': 'Presupuesto por sobres',
  'favorite': 'Reportes favoritos',
  'offline': 'Registro sin conexión',
};
void openTool(BuildContext context, String kind) {
  final Widget page = switch (kind) {
    'import' => const BankImportPage(),
    'split' => const TransactionsPage(initialSplit: true),
    'offline' => const PendingQueuePage(),
    'backup' => const FinanceBackupPage(),
    'networth' => const NetworthPage(),
    _ => ToolCollectionPage(kind: kind),
  };
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
}

class FinanceToolsPage extends StatelessWidget {
  const FinanceToolsPage({super.key});
  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'finance_tools',
    ready: true,
    child: Scaffold(
      appBar: responsiveAppBar(
        context,
        title: const Text('Importar, organizar y analizar'),
        actions: const [AppHelpButton(topic: 'finance_tools')],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              const GuideAnchor(
                id: 'intro',
                child: Text(
                  'Elige qué quieres hacer',
                  style: TextStyle(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'controls',
                child: Column(
                  children: [
                    for (final e in toolTitles.entries)
                      Card(
                        child: ListTile(
                          leading: Icon(switch (e.key) {
                            'import' => Icons.upload_file,
                            'rule' => Icons.rule,
                            'split' => Icons.call_split,
                            'backup' => Icons.backup_outlined,
                            'networth' => Icons.show_chart,
                            'envelope' => Icons.wallet_outlined,
                            'favorite' => Icons.bookmark_outline,
                            _ => Icons.cloud_upload_outlined,
                          }),
                          title: Text(e.value),
                          subtitle: Text(switch (e.key) {
                            'import' =>
                              'CSV y Excel con revisión antes de guardar',
                            'rule' => 'Sugerencias por descripción y tipo',
                            'split' => 'Un débito, varias categorías',
                            'backup' => 'Datos y comprobantes de tu usuario',
                            'networth' =>
                              'Situación actual y capturas desde hoy',
                            'envelope' =>
                              'Asignaciones acumuladas y gasto real',
                            'favorite' => 'Guarda los filtros de tus gráficas',
                            _ => 'Pendientes privados de este dispositivo',
                          }),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => openTool(context, e.key),
                        ),
                      ),
                  ],
                ),
              ),
              const GuideAnchor(
                id: 'results',
                child: Padding(
                  padding: EdgeInsets.all(AppSpace.md),
                  child: Text(
                    'Las importaciones y registros pendientes se revisan antes de afectar tus cuentas. Un pendiente local todavía no cambia el saldo.',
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

class ToolCollectionPage extends StatefulWidget {
  const ToolCollectionPage({super.key, required this.kind});
  final String kind;
  @override
  State<ToolCollectionPage> createState() => _ToolCollectionPageState();
}

class _ToolCollectionPageState extends State<ToolCollectionPage> {
  ToolRow? catalog;
  List<ToolRow> items = [], envelopeTotals = [];
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => busy = true);
    try {
      final c = await toolsCatalog();
      final envelopeData = widget.kind == 'envelope'
          ? Map<String, dynamic>.from(
              await toolRpc('app_envelope_overview_v1', {
                    'p_today': toolDay(DateTime.now()),
                  })
                  as Map,
            )
          : null;
      final list = envelopeData == null
          ? toolRows(c['items']).where((x) => x['kind'] == widget.kind).toList()
          : toolRows(envelopeData['items']);
      if (mounted)
        setState(() {
          catalog = c;
          items = list;
          envelopeTotals = envelopeData == null
              ? []
              : toolRows(envelopeData['totals']);
          error = null;
        });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit([ToolRow? old]) async {
    final data = await showDialog<ToolRow>(
      context: context,
      builder: (_) =>
          ToolItemDialog(kind: widget.kind, catalog: catalog!, old: old),
    );
    if (data == null) return;
    setState(() => busy = true);
    try {
      await saveTool(widget.kind, data, old);
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(ToolRow row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Eliminar este elemento?'),
        content: const Text(
          'Esto no elimina movimientos ni cambia saldos bancarios.',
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
    if (yes != true) return;
    setState(() => busy = true);
    try {
      await toolRpc('app_tools_delete_v1', {
        'p_id': row['id'],
        'p_expected': row['updated_at'],
      });
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'tools_${widget.kind}',
    ready: catalog != null && !busy,
    child: Scaffold(
      appBar: responsiveAppBar(
        context,
        title: Text(toolTitles[widget.kind] ?? 'Activos'),
        actions: [
          AppHelpButton(topic: 'tools_${widget.kind}'),
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 950),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              GuideAnchor(
                id: 'intro',
                child: Text(switch (widget.kind) {
                  'rule' =>
                    'La primera regla coincidente sugiere la categoría. Una categoría elegida manualmente tiene prioridad.',
                  'envelope' =>
                    'Cada sobre conserva lo asignado menos el gasto desde su fecha de inicio. El sobrante sigue disponible el mes siguiente. Incluye gastos de cuentas y tarjetas en su moneda original. No crea movimientos ni se suma a las reservas de metas.',
                  'favorite' =>
                    'Abre un reporte guardado o usa el marcador de una gráfica para guardar sus filtros.',
                  _ =>
                    'Valores actuales estimados por ti. No registres aquí dinero que ya está en tus cuentas ni préstamos por cobrar.',
                }),
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                SelectableText(
                  error!,
                  style: const TextStyle(color: Colors.red),
                ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'controls',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: busy || catalog == null ? null : () => edit(),
                    icon: const Icon(Icons.add),
                    label: Text(
                      widget.kind == 'envelope'
                          ? 'Crear sobre'
                          : widget.kind == 'favorite'
                          ? 'Nuevo reporte'
                          : 'Añadir',
                    ),
                  ),
                ),
              ),
              GuideAnchor(
                id: 'results',
                child: Column(
                  children: [
                    for (final total in envelopeTotals)
                      Card(
                        child: ListTile(
                          title: Text('Sin asignar · ${total['currency']}'),
                          subtitle: const Text(
                            'Cuentas menos reservas de metas y sobres disponibles. No descuenta compromisos futuros.',
                          ),
                          trailing: Text(
                            formatMoneyCents(
                              moneyCents(total['unassigned']),
                              '${total['currency']}',
                            ),
                            style: TextStyle(
                              color:
                                  displayUnitsRounded(
                                        moneyCents(total['unassigned']),
                                      ) <
                                      0
                                  ? Colors.red
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    if (envelopeTotals.any(
                      (t) =>
                          displayUnitsRounded(moneyCents(t['unassigned'])) < 0,
                    ))
                      const Text(
                        'Las asignaciones superan el saldo actual. Revisa los sobres y las metas; esto no crea dinero.',
                      ),
                    if (items.isEmpty && !busy)
                      const Padding(
                        padding: EdgeInsets.all(AppSpace.lg),
                        child: Text(
                          'Todavía no hay elementos. Empieza con Añadir.',
                        ),
                      ),
                    for (final row in items)
                      Builder(
                        builder: (context) {
                          final d = Map<String, dynamic>.from(
                            row['data'] as Map,
                          );
                          return Card(
                            child: ListTile(
                              isThreeLine: widget.kind == 'envelope',
                              title: Text('${d['name']}'),
                              subtitle: Text(switch (widget.kind) {
                                'rule' =>
                                  '${d['type'] == 'income' ? 'Ingreso' : 'Gasto'} · contiene «${d['contains']}»',
                                'favorite' =>
                                  '${{'accounts': 'Cuentas', 'cards': 'Tarjetas', 'debts': 'Deudas'}[d['source']]} · ${{'expense': 'Gastos', 'income': 'Ingresos', 'payment': 'Pagos', 'new_debt': 'Deudas registradas', 'all_income': 'Entradas', 'all_expense': 'Salidas'}[d['kind']]} · ${d['currency']}',
                                'envelope' =>
                                  'Asignado: ${formatMoneyCents(moneyCents(d['amount']), '${d['currency']}')} · Gastado: ${formatMoneyCents(moneyCents(row['spent']), '${d['currency']}')}\nDisponible: ${formatMoneyCents(moneyCents(row['remaining']), '${d['currency']}')}',
                                _ => formatMoneyCents(
                                  moneyCents(d['amount']),
                                  '${d['currency']}',
                                ),
                              }),
                              onTap: busy
                                  ? null
                                  : () => widget.kind == 'favorite'
                                        ? Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  SavedLineReport(data: d),
                                            ),
                                          )
                                        : edit(row),
                              trailing: PopupMenuButton<String>(
                                enabled: !busy,
                                onSelected: (v) =>
                                    v == 'edit' ? edit(row) : remove(row),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Editar'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Eliminar'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ToolItemDialog extends StatefulWidget {
  const ToolItemDialog({
    super.key,
    required this.kind,
    required this.catalog,
    this.old,
  });
  final String kind;
  final ToolRow catalog;
  final ToolRow? old;
  @override
  State<ToolItemDialog> createState() => _ToolItemDialogState();
}

class _ToolItemDialogState extends State<ToolItemDialog> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      amount = TextEditingController(),
      contains = TextEditingController();
  String currency = 'USD',
      type = 'expense',
      source = 'accounts',
      grouping = 'week';
  String? category;
  DateTime since = DateTime(DateTime.now().year, DateTime.now().month);
  @override
  void initState() {
    super.initState();
    final d = widget.old?['data'] as Map?;
    if (d != null) {
      name.text = '${d['name']}';
      amount.text = '${d['amount'] ?? 0}';
      contains.text = '${d['contains'] ?? ''}';
      currency = '${d['currency'] ?? 'USD'}';
      type = '${d['type'] ?? d['kind'] ?? 'expense'}';
      category = d['category_id'] as String?;
      source = '${d['source'] ?? 'accounts'}';
      grouping = '${d['grouping'] ?? 'week'}';
      since = DateTime.tryParse('${d['since']}') ?? since;
    }
  }

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    contains.dispose();
    super.dispose();
  }

  Widget choice(
    String label,
    String value,
    Map<String, String> values,
    void Function(String) v,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label$value'),
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    isExpanded: true,
    items: [
      for (final e in values.entries)
        DropdownMenuItem(value: e.key, child: Text(e.value)),
    ],
    onChanged: (s) {
      if (s != null) setState(() => v(s));
    },
  );
  @override
  Widget build(BuildContext context) {
    final cats = toolRows(widget.catalog['categories'])
        .where(
          (x) =>
              x['category_type'] ==
                  (widget.kind == 'envelope' ? 'expense' : type) &&
              x['is_active'] != false,
        )
        .toList();
    return AlertDialog(
      title: Text(widget.old == null ? 'Añadir' : 'Editar'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  maxLength: 100,
                  validator: (s) => s == null || s.trim().isEmpty
                      ? 'Escribe un nombre'
                      : null,
                ),
                if (widget.kind == 'rule') ...[
                  choice(
                    'Tipo',
                    type,
                    {'expense': 'Gasto', 'income': 'Ingreso'},
                    (s) {
                      type = s;
                      category = null;
                    },
                  ),
                  TextFormField(
                    controller: contains,
                    decoration: const InputDecoration(
                      labelText: 'La descripción contiene',
                    ),
                    maxLength: 100,
                    validator: (s) => (s?.trim().length ?? 0) < 2
                        ? 'Escribe al menos dos letras'
                        : null,
                  ),
                ],
                if (['rule', 'envelope'].contains(widget.kind))
                  DropdownButtonFormField<String>(
                    key: ValueKey('$type$category'),
                    initialValue: cats.any((c) => c['id'] == category)
                        ? category
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      for (final c in cats)
                        DropdownMenuItem(
                          value: '${c['id']}',
                          child: Text('${c['name']}'),
                        ),
                    ],
                    onChanged: (s) => category = s,
                    validator: (s) =>
                        s == null ? 'Selecciona una categoría' : null,
                  ),
                if (widget.kind != 'rule')
                  choice('Moneda', currency, {
                    'USD': 'Dólares',
                    'NIO': 'Córdobas',
                  }, (s) => currency = s),
                if (['asset', 'envelope'].contains(widget.kind))
                  TextFormField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: widget.kind == 'asset'
                          ? 'Valor estimado actual'
                          : 'Total asignado acumulado',
                    ),
                    validator: (s) {
                      try {
                        if (moneyCents(s!.replaceAll(',', '.')) < 0)
                          return 'Usa un importe positivo';
                        return null;
                      } catch (_) {
                        return 'Importe con hasta 6 decimales';
                      }
                    },
                  ),
                if (widget.kind == 'envelope')
                  TextButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: since,
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (d != null) setState(() => since = d);
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text('Contar gasto desde ${toolDay(since)}'),
                  ),
                if (widget.kind == 'favorite') ...[
                  choice(
                    'Origen',
                    source,
                    {
                      'accounts': 'Cuentas',
                      'cards': 'Tarjetas',
                      'debts': 'Deudas',
                    },
                    (s) {
                      source = s;
                      type = s == 'debts' ? 'payment' : 'expense';
                    },
                  ),
                  choice(
                    'Mostrar',
                    type,
                    source == 'accounts'
                        ? {
                            'expense': 'Gastos',
                            'income': 'Ingresos',
                            'all_income': 'Entradas con transferencias',
                            'all_expense': 'Salidas con transferencias',
                          }
                        : source == 'cards'
                        ? {'expense': 'Gasto neto', 'payment': 'Pagos'}
                        : {
                            'payment': 'Pagos',
                            'new_debt': 'Deudas registradas',
                          },
                    (s) => type = s,
                  ),
                  choice('Agrupar', grouping, {
                    'day': 'Días',
                    'week': 'Semanas',
                    'month': 'Meses',
                  }, (s) => grouping = s),
                  const Text(
                    'Se abrirá el mes actual con todas las entidades. Desde una gráfica puedes guardar una selección y fechas concretas.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!form.currentState!.validate()) return;
            Navigator.pop(context, <String, dynamic>{
              if (widget.old?['data'] is Map)
                ...Map<String, dynamic>.from(widget.old!['data'] as Map),
              'name': name.text.trim(),
              if (widget.kind == 'rule') ...{
                'contains': contains.text.trim(),
                'type': type,
                'category_id': category,
              },
              if (widget.kind != 'rule') 'currency': currency,
              if (['asset', 'envelope'].contains(widget.kind))
                'amount': decimalUnits(
                  moneyCents(amount.text.replaceAll(',', '.')),
                ),
              if (widget.kind == 'envelope') ...{
                'since': toolDay(since),
                'category_id': category,
              },
              if (widget.kind == 'favorite') ...{
                'source': source,
                'kind': type,
                'grouping': grouping,
                'cumulative': false,
              },
            });
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class SavedLineReport extends StatefulWidget {
  const SavedLineReport({super.key, required this.data});
  final ToolRow data;
  @override
  State<SavedLineReport> createState() => _SavedLineReportState();
}

class _SavedLineReportState extends State<SavedLineReport> {
  ToolRow? options;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final o = await lineOptions();
      if (mounted) setState(() => options = o);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: responsiveAppBar(context, title: Text('${widget.data['name']}')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.md),
      child: error != null
          ? Text(error!)
          : options == null
          ? const LinearProgressIndicator()
          : LineEvolutionChart(
              source: '${widget.data['source']}',
              options: toolRows(options![widget.data['source']]),
              revision: 0,
              accountTransfers: widget.data['source'] == 'accounts',
              initialPreset: widget.data,
            ),
    ),
  );
}
