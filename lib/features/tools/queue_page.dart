import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../help/app_help.dart';
import 'tools_repository.dart';

class PendingQueuePage extends StatefulWidget {
  const PendingQueuePage({super.key, this.startNew = false});
  final bool startNew;
  @override
  State<PendingQueuePage> createState() => _PendingQueuePageState();
}

class _PendingQueuePageState extends State<PendingQueuePage>
    with WidgetsBindingObserver {
  ToolRow? catalog;
  List<ToolRow> rows = [];
  bool busy = false, cached = false, refreshing = false;
  String? notice;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && !busy) load();
  }

  Future<void> load() async {
    if (busy || refreshing) return;
    setState(() => refreshing = true);
    try {
      final initialRows = await pendingMovements();
      if (mounted) setState(() => rows = initialRows);
      final local = await cachedTools();
      if (local != null && mounted) setState(() => catalog = local);
      try {
        final fresh = await toolsCatalog().timeout(const Duration(seconds: 6));
        await cacheTools(fresh);
        if (mounted)
          setState(() {
            catalog = fresh;
            cached = false;
          });
      } catch (_) {
        if (mounted) setState(() => cached = true);
      }
      final list = await pendingMovements();
      if (mounted) setState(() => rows = list);
    } catch (e) {
      if (mounted) setState(() => notice = '$e');
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  Future<void> add() async {
    final row = await showDialog<ToolRow>(
      context: context,
      builder: (_) =>
          QueuedMovementDialog(catalog: catalog!, split: widget.startNew),
    );
    if (row == null) return;
    setState(() => busy = true);
    try {
      await enqueueMovement(row);
      if (mounted)
        setState(
          () => notice =
              'Guardado en este dispositivo. Pulsa Sincronizar para enviarlo.',
        );
    } catch (e) {
      if (mounted) setState(() => notice = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
    await load();
  }

  Future<void> sync() async {
    setState(() => busy = true);
    try {
      final issue = await syncPending();
      if (mounted)
        setState(
          () => notice =
              issue ??
              'Todos los pendientes quedaron confirmados. Actualiza las cuentas o Inicio.',
        );
    } catch (e) {
      if (mounted) setState(() => notice = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
    await load();
  }

  Future<void> discard(ToolRow row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Descartar el pendiente local?'),
        content: const Text(
          'Esto no anula un movimiento que haya llegado al servidor. Si se cortó la conexión durante un envío, sincroniza primero: el reintento reconoce el mismo registro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await discardPending('${row['id']}');
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: widget.startNew ? 'tools_split' : 'tools_offline',
    ready: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.startNew ? 'Compras divididas' : 'Pendientes de sincronizar',
        ),
        actions: [
          AppHelpButton(
            topic: widget.startNew ? 'tools_split' : 'tools_offline',
          ),
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              const GuideAnchor(
                id: 'intro',
                child: Text(
                  'Los pendientes se guardan solo en este dispositivo y usuario. No afectan saldos hasta confirmarlos. No borres los datos del navegador antes de sincronizar. Admite ingresos y gastos sin adjuntos; pagos y transferencias se registran en línea desde su módulo.',
                ),
              ),
              if (cached)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                  child: Text(
                    'Usando las cuentas y categorías guardadas en la última visita. El servidor volverá a validarlas al sincronizar.',
                  ),
                ),
              if (catalog == null && !busy)
                const Text(
                  'Abre esta pantalla una vez con conexión para preparar cuentas y categorías.',
                ),
              if (busy || refreshing) const LinearProgressIndicator(),
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: SelectableText(notice!),
                ),
              GuideAnchor(
                id: 'controls',
                child: Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.sm,
                  children: [
                    FilledButton.icon(
                      onPressed: busy || catalog == null ? null : add,
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo registro'),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy || rows.isEmpty ? null : sync,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text('Sincronizar (${rows.length})'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'results',
                child: Column(
                  children: [
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(AppSpace.lg),
                        child: Text(
                          'No hay registros pendientes en este dispositivo.',
                        ),
                      ),
                    for (final item in rows)
                      Builder(
                        builder: (_) {
                          final r = item['row'] as Map;
                          return Card(
                            child: ListTile(
                              title: Text(
                                '${r['description'] ?? r['transaction_type']}',
                              ),
                              subtitle: Text(
                                '${r['transaction_date']}\n${r['parts'] == null ? 'Una categoría' : '${(r['parts'] as List).length} categorías'} · Pendiente local',
                              ),
                              isThreeLine: true,
                              trailing: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    formatMoneyCents(
                                      moneyCents(r['amount']),
                                      '${r['currency']}',
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Descartar pendiente local',
                                    onPressed: busy
                                        ? null
                                        : () => discard(item),
                                    icon: const Icon(Icons.close),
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

class QueuedMovementDialog extends StatefulWidget {
  const QueuedMovementDialog({
    super.key,
    required this.catalog,
    this.split = false,
  });
  final ToolRow catalog;
  final bool split;
  @override
  State<QueuedMovementDialog> createState() => _QueuedMovementDialogState();
}

class _QueuedMovementDialogState extends State<QueuedMovementDialog> {
  final form = GlobalKey<FormState>();
  final amount = TextEditingController(),
      description = TextEditingController(),
      reference = TextEditingController();
  String type = 'expense';
  String? account, category;
  DateTime date = DateTime.now();
  bool split = false;
  String? error;
  final parts = <ToolRow>[];
  List<ToolRow> get accounts => toolRows(
    widget.catalog['accounts'],
  ).where((a) => a['is_active'] != false).toList();
  List<ToolRow> get categories => toolRows(widget.catalog['categories'])
      .where((a) => a['category_type'] == type && a['is_active'] != false)
      .toList();
  String get currency =>
      '${accounts.where((a) => a['id'] == account).firstOrNull?['currency'] ?? 'USD'}';
  @override
  void initState() {
    super.initState();
    split = widget.split;
    account = accounts.firstOrNull?['id'] as String?;
    if (split) {
      parts.addAll([
        {'_key': toolOperationId(), 'category_id': null, 'amount': ''},
        {'_key': toolOperationId(), 'category_id': null, 'amount': ''},
      ]);
    }
  }

  @override
  void dispose() {
    amount.dispose();
    description.dispose();
    reference.dispose();
    super.dispose();
  }

  void save() {
    if (!form.currentState!.validate()) return;
    try {
      final value = moneyCents(amount.text.replaceAll(',', '.'));
      if (value <= 0) throw StateError('El importe debe ser mayor a cero.');
      final output = <ToolRow>[];
      if (split) {
        for (final p in parts) {
          if (p['category_id'] == null)
            throw StateError('Selecciona la categoría de cada parte.');
          final u = moneyCents('${p['amount']}'.replaceAll(',', '.'));
          if (u <= 0) throw StateError('Cada parte debe ser positiva.');
          output.add({
            'category_id': p['category_id'],
            'amount': decimalUnits(u),
          });
        }
        if (output.fold<int>(0, (s, p) => s + moneyCents(p['amount'])) != value)
          throw StateError('Las partes deben sumar exactamente el total.');
      }
      final rule = matchingRule(
        validRules(widget.catalog),
        type,
        description.text,
      );
      Navigator.pop(context, <String, dynamic>{
        'account_id': account,
        'transaction_type': type,
        'currency': currency,
        'amount': decimalUnits(value),
        'description': description.text.trim(),
        'reference': reference.text.trim(),
        'transaction_date': DateTime(
          date.year,
          date.month,
          date.day,
          12,
        ).toUtc().toIso8601String(),
        'category_id': split ? null : category ?? rule?['category_id'],
        'apply_rules': false,
        if (split) 'parts': output,
      });
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registrar ingreso o gasto'),
    content: SizedBox(
      width: 580,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: const [
                  DropdownMenuItem(value: 'expense', child: Text('Gasto')),
                  DropdownMenuItem(value: 'income', child: Text('Ingreso')),
                ],
                onChanged: (v) => setState(() {
                  type = v!;
                  category = null;
                  for (final p in parts) p['category_id'] = null;
                }),
              ),
              DropdownButtonFormField<String>(
                initialValue: account,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Cuenta'),
                items: [
                  for (final a in accounts)
                    DropdownMenuItem(
                      value: '${a['id']}',
                      child: Text('${a['name']} · ${a['currency']}'),
                    ),
                ],
                onChanged: (s) => setState(() => account = s),
                validator: (s) => s == null ? 'Selecciona cuenta' : null,
              ),
              TextFormField(
                controller: amount,
                decoration: InputDecoration(labelText: 'Total · $currency'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (s) =>
                    s == null || s.isEmpty ? 'Escribe el importe' : null,
              ),
              TextFormField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Descripción'),
                maxLength: 500,
                onChanged: (_) => setState(() {}),
              ),
              TextFormField(
                controller: reference,
                decoration: const InputDecoration(labelText: 'Referencia'),
                maxLength: 200,
              ),
              TextButton.icon(
                onPressed: () async {
                  final v = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200),
                  );
                  if (v != null) setState(() => date = v);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(toolDay(date)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dividir en categorías'),
                value: split,
                onChanged: (v) => setState(() {
                  split = v;
                  if (parts.isEmpty)
                    parts.addAll([
                      {
                        '_key': toolOperationId(),
                        'category_id': null,
                        'amount': '',
                      },
                      {
                        '_key': toolOperationId(),
                        'category_id': null,
                        'amount': '',
                      },
                    ]);
                }),
              ),
              if (!split) ...[
                DropdownButtonFormField<String>(
                  key: ValueKey('$type$category'),
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Categoría (opcional)',
                  ),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(
                        value: '${c['id']}',
                        child: Text('${c['name']}'),
                      ),
                  ],
                  onChanged: (s) => setState(() => category = s),
                ),
                if (category == null &&
                    matchingRule(
                          validRules(widget.catalog),
                          type,
                          description.text,
                        ) !=
                        null)
                  const Text(
                    'Se aplicará la primera regla que coincide con la descripción.',
                  ),
              ],
              if (split) ...[
                for (var i = 0; i < parts.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(
                              '${parts[i]['_key']}$type${parts[i]['category_id']}',
                            ),
                            initialValue: parts[i]['category_id'] as String?,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Categoría ${i + 1}',
                            ),
                            items: [
                              for (final c in categories)
                                DropdownMenuItem(
                                  value: '${c['id']}',
                                  child: Text('${c['name']}'),
                                ),
                            ],
                            onChanged: (s) => parts[i]['category_id'] = s,
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        SizedBox(
                          width: 125,
                          child: TextFormField(
                            key: ValueKey('amount${parts[i]['_key']}'),
                            initialValue: '${parts[i]['amount']}',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Importe',
                            ),
                            onChanged: (s) => parts[i]['amount'] = s,
                          ),
                        ),
                        if (parts.length > 2)
                          IconButton(
                            onPressed: () => setState(() => parts.removeAt(i)),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  onPressed: parts.length >= 30
                      ? null
                      : () => setState(
                          () => parts.add({
                            '_key': toolOperationId(),
                            'category_id': null,
                            'amount': '',
                          }),
                        ),
                  icon: const Icon(Icons.add),
                  label: const Text('Otra categoría'),
                ),
              ],
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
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
      FilledButton(onPressed: save, child: const Text('Guardar pendiente')),
    ],
  );
}
