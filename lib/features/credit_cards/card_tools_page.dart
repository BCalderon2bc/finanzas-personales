import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../data/card_tools_repository.dart';
import '../../data/card_statement_logic.dart' show shortStatementDate;
import '../../utils/money.dart';
import '../help/app_help.dart';
import '../person_accounts/person_receipts_dialog.dart';
import 'card_tools_logic.dart';
import 'credit_card_statements_page.dart';
import 'zero_plans_page.dart';

class CardToolsPage extends StatefulWidget {
  const CardToolsPage({
    super.key,
    required this.card,
    this.initialKind = 'unassigned',
    this.group,
    this.currency,
  });
  final CardToolRow card;
  final String initialKind;
  final String? group, currency;
  @override
  State<CardToolsPage> createState() => _CardToolsPageState();
}

class _CardToolsPageState extends State<CardToolsPage> {
  final repository = CardToolsRepository();
  final controller = ScrollController();
  late String kind = widget.initialKind;
  DateTime? month;
  List<CardToolRow> rows = [], statements = [];
  bool loading = false, saving = false, more = false;
  String? error;
  int request = 0;
  CardToolRow? freshCard;
  bool get detail => kind == 'recurring_detail';
  bool get periodFilter => !{'ending', 'history'}.contains(kind);
  @override
  void initState() {
    super.initState();
    if ({'cycles', 'receipts'}.contains(kind))
      month = DateTime(DateTime.now().year, DateTime.now().month);
    load();
  }

  @override
  void dispose() {
    request++;
    controller.dispose();
    super.dispose();
  }

  Future<void> load({bool next = false}) async {
    if (saving) return;
    final token = ++request;
    setState(() {
      loading = true;
      error = null;
      if (!next) rows = [];
    });
    try {
      final data = await repository.load(
        '${widget.card['id']}',
        kind,
        month: periodFilter ? month : null,
        cursor: next && rows.isNotEmpty
            ? {'date': rows.last['date'], 'key': rows.last['key']}
            : null,
        group: widget.group,
        currency: widget.currency,
      );
      if (!mounted || token != request) return;
      setState(() {
        rows = [...rows, ...cardToolRows(data['rows'])];
        statements = cardToolRows(data['statements']);
        freshCard = Map<String, dynamic>.from(data['card'] as Map);
        more = data['has_more'] == true;
        loading = false;
      });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          loading = false;
          error = '$e';
        });
    }
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String amount(dynamic value, dynamic currency) => value == null
      ? 'Sin dato'
      : formatMoneyCents(moneyCents(value), '$currency');
  Widget hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
    child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
  );
  Widget figure(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.micro),
    child: Wrap(
      spacing: AppSpace.md,
      runSpacing: AppSpace.micro,
      children: [
        Text(label),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: AppType.section,
          ),
        ),
      ],
    ),
  );
  Future<void> receipts(CardToolRow row) async {
    await showDialog<void>(
      context: context,
      builder: (_) => PersonReceiptsDialog.movement(
        table: 'credit_card_transactions',
        entryId: '${row['id']}',
        writable: true,
      ),
    );
    if (mounted) await load();
  }

  Future<void> chooseMonth() async {
    final d = await showDatePicker(
      context: context,
      initialDate: month ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (d != null && mounted) {
      setState(() => month = DateTime(d.year, d.month));
      await load();
    }
  }

  Future<void> apply(CardToolRow row) async {
    final available = statements
        .where((s) => s['currency'] == row['currency'])
        .toList();
    if (available.isEmpty) {
      message(
        'No hay un corte vigente en ${row['currency']}. Revísalo en Cortes y pagos.',
      );
      return;
    }
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Aplicar el pago completo a un corte'),
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Text(
              'Pago registrado: ${amount(row['amount'], row['currency'])}. Solo cambia su vínculo; no crea otro pago ni descuenta de nuevo. Elige el corte después de comprobarlo en el estado de cuenta.',
            ),
          ),
          for (final s in available)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, '${s['id']}'),
              child: Text(
                'Corte ${shortStatementDate(s['closing_date'])}\nSaldo original: ${amount(s['balance_due'], s['currency'])} · Vence ${shortStatementDate(s['due_date'])}',
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => saving = true);
    try {
      await repository.apply(selected, '${row['id']}');
      message('Pago vinculado. No se creó otro movimiento.');
    } catch (e) {
      message('No se pudo vincular: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
        await load();
      }
    }
  }

  Future<void> organize(CardToolRow row) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _OrganizeCardMovement(
        row: row,
        statements: statements,
        repository: repository,
      ),
    );
    if (changed == true && mounted) await load();
  }

  Future<void> open(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) await load();
  }

  Widget movement(CardToolRow row) {
    final cycle = cardCycleInfo(row, freshCard?['closing_day']);
    return card([
      Text('${row['title']}', style: Theme.of(context).textTheme.titleMedium),
      figure('Importe original', amount(row['amount'], row['currency'])),
      Text(
        "${shortStatementDate(row['date'])} · ${{'payment': 'Pago', 'purchase': 'Compra', 'refund': 'Devolución', 'interest': 'Interés', 'fee': 'Cargo'}[row['transaction_type']] ?? row['transaction_type']}",
      ),
      if (kind == 'unassigned') ...[
        const SizedBox(height: AppSpace.sm),
        const Text(
          'Este pago ya redujo la deuda registrada; falta revisar a qué corte corresponde.',
        ),
        if (moneyCents(row['quota_applied'] ?? '0') > 0)
          hint(
            'Aplicado a cuotas: ${amount(row['quota_applied'], row['currency'])}. No vuelvas a pagarlo; revisa sus vínculos.',
          ),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            FilledButton.tonalIcon(
              onPressed: saving || loading ? null : () => apply(row),
              icon: const Icon(Icons.link),
              label: const Text('Aplicar al corte'),
            ),
          ],
        ),
      ] else if (kind != 'receipts') ...[
        Text(
          'Contabilización: ${row['posted_on'] == null ? 'Sin confirmar' : shortStatementDate(row['posted_on'])}',
        ),
        if (cycle.voided)
          hint('El corte vinculado fue anulado. Revisa o quita el vínculo.'),
        if (!cycle.voided)
          Text(
            cycle.date == null
                ? 'Sin día de corte suficiente para estimarlo.'
                : '${cycle.confirmed ? 'Corte confirmado' : 'Corte estimado'}: ${shortStatementDate(cycle.date)}',
          ),
        if (!cycle.confirmed && !cycle.historical)
          hint(
            'Referencia con el día de corte actual: no hay condiciones guardadas para la fecha de compra.',
          ),
        if (cycle.nearCut)
          hint(
            'Está cerca del corte. Confirma cuándo lo contabilizó el banco.',
          ),
        if ((row['possible_duplicates'] as num? ?? 0) > 0)
          hint(
            'Hay ${row['possible_duplicates']} registros de mismo concepto, moneda e importe en ±3 días. Comprueba si son compras distintas.',
          ),
        OutlinedButton.icon(
          onPressed: saving || loading ? null : () => organize(row),
          icon: const Icon(Icons.edit_calendar),
          label: const Text('Organizar fechas y concepto'),
        ),
      ],
      TextButton.icon(
        onPressed: saving || loading ? null : () => receipts(row),
        icon: const Icon(Icons.attach_file),
        label: Text(kind == 'receipts' ? 'Añadir comprobante' : 'Comprobantes'),
      ),
    ]);
  }

  Widget card(List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: AppSpace.md),
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
  String conditionValue(
    String key,
    dynamic value,
    Map<String, dynamic> snapshot,
  ) {
    if (value == null) return 'Sin definir';
    if ({'credit_limit', 'annual_fee'}.contains(key))
      return amount(value, snapshot['currency']);
    if (key.startsWith('annual_interest_rate') || key == 'minimum_payment_rate')
      return '${num.tryParse('$value') ?? value}%';
    if (key == 'limit_exchange_rate') return 'C\$$value por USD 1';
    if ({'closing_day', 'payment_day'}.contains(key))
      return '${num.tryParse('$value')?.toInt() ?? value}';
    return '$value';
  }

  Widget item(CardToolRow row) {
    if (kind == 'history') {
      final before = row['before'] is Map
          ? Map<String, dynamic>.from(row['before'] as Map)
          : null;
      final after = Map<String, dynamic>.from(row['after'] as Map);
      return card([
        Text(
          row['kind'] == 'baseline'
              ? 'Primera instantánea conocida'
              : row['kind'] == 'created'
              ? 'Tarjeta creada'
              : 'Condiciones actualizadas',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          '${shortStatementDate(row['date'])} · ${DateTime.tryParse('${row['date']}')?.toLocal().toString().substring(11, 19) ?? ''}',
        ),
        for (final key in changedConditionKeys(before, after))
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conditionLabels[key]!,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (before != null)
                  Text('Antes: ${conditionValue(key, before[key], before)}'),
                Text(
                  '${before == null ? '' : 'Ahora: '}${conditionValue(key, after[key], after)}',
                ),
              ],
            ),
          ),
        if (row['kind'] == 'baseline')
          hint(
            'Se conoce desde esta fecha; no indica cuándo comenzó a aplicarlo el banco.',
          ),
        if (row['kind'] == 'changed')
          hint(
            'Cambio de configuración, no cargo cobrado ni movimiento de dinero.',
          ),
      ]);
    }
    if (kind == 'ending')
      return card([
        Text('${row['title']}', style: Theme.of(context).textTheme.titleMedium),
        figure(
          'Por pagar según el plan',
          amount(row['remaining'], row['currency']),
        ),
        Text(
          '${row['installments']} cuotas pendientes · ${row['in_cuts']} vinculadas a cortes',
        ),
        Text(
          'Próxima: ${shortStatementDate(row['next_due'])} · Última programada: ${shortStatementDate(row['date'])}',
        ),
        figure(
          'Cuota mensual de referencia',
          amount(row['monthly'], row['currency']),
        ),
        hint(
          'Al completar el plan dejarías de reservar esta cuota; no es dinero disponible adicional ahora.',
        ),
        OutlinedButton(
          onPressed: () => open(ZeroPlansPage(card: widget.card)),
          child: const Text('Revisar plan y pagos'),
        ),
      ]);
    if (kind == 'recurring') {
      final difference = row['previous'] == null
          ? null
          : moneyCents(row['amount']) - moneyCents(row['previous']);
      return card([
        Text('${row['title']}', style: Theme.of(context).textTheme.titleMedium),
        Text(
          row['confirmed'] == true
              ? 'Concepto marcado como recurrente'
              : 'Posible cargo recurrente · por confirmar',
        ),
        figure('Último cobro', amount(row['amount'], row['currency'])),
        Text(shortStatementDate(row['date'])),
        if (difference != null) ...[
          Text(
            'Anterior comparable: ${amount(row['previous'], row['currency'])} · ${shortStatementDate(row['prior_date'])}',
          ),
          figure(
            difference > 0
                ? 'Subió'
                : difference < 0
                ? 'Bajó'
                : 'Sin cambio',
            formatMoneyCents(difference.abs(), '${row['currency']}'),
          ),
        ] else
          hint('Falta otro cobro en la misma moneda para comparar.'),
        if ((row['possible_duplicates'] as num? ?? 0) > 0)
          hint(
            'Hay cobros parecidos cercanos: revisa sus movimientos antes de decidir si se repitió uno.',
          ),
        OutlinedButton.icon(
          onPressed: () => open(
            CardToolsPage(
              card: widget.card,
              initialKind: 'recurring_detail',
              group: '${row['group']}',
              currency: '${row['currency']}',
            ),
          ),
          icon: const Icon(Icons.manage_search),
          label: const Text('Ver cobros y confirmar concepto'),
        ),
      ]);
    }
    return movement(row);
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'card_tools',
    ready: !loading && error == null,
    scrollController: controller,
    excludedTargets: detail ? const {'mode'} : const {},
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Revisar y organizar tarjeta'),
        actions: [
          const AppHelpButton(topic: 'card_tools'),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: loading || saving ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.all(AppSpace.md),
              children: [
                Text(
                  '${widget.card['name'] ?? 'Tarjeta'}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpace.md),
                if (!detail)
                  GuideAnchor(
                    id: 'mode',
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(kind),
                      initialValue: kind,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: '¿Qué quieres revisar?',
                      ),
                      items: [
                        for (final e in cardToolTitles.entries)
                          DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: loading || saving
                          ? null
                          : (v) {
                              if (v == null) return;
                              setState(() {
                                kind = v;
                                month = {'cycles', 'receipts'}.contains(v)
                                    ? DateTime(
                                        DateTime.now().year,
                                        DateTime.now().month,
                                      )
                                    : null;
                              });
                              load();
                            },
                    ),
                  ),
                GuideAnchor(
                  id: 'period',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                    child: periodFilter
                        ? Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.sm,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                month == null
                                    ? (kind == 'recurring'
                                          ? 'Últimos 12 meses'
                                          : 'Todo el historial')
                                    : 'Mes: ${month!.month}/${month!.year}',
                              ),
                              TextButton.icon(
                                onPressed: loading || saving
                                    ? null
                                    : chooseMonth,
                                icon: const Icon(Icons.calendar_month),
                                label: const Text('Elegir mes'),
                              ),
                              if (month != null)
                                TextButton(
                                  onPressed: loading || saving
                                      ? null
                                      : () {
                                          setState(() => month = null);
                                          load();
                                        },
                                  child: const Text('Quitar filtro'),
                                ),
                            ],
                          )
                        : const Text(
                            'Historial registrado · importes en su moneda original',
                          ),
                  ),
                ),
                GuideAnchor(
                  id: 'scope',
                  child: hint(
                    detail
                        ? 'Movimientos de este concepto y moneda. La semejanza no confirma una suscripción: revisa descripción, fecha y comprobante antes de marcarla.'
                        : cardToolDescriptions[kind]!,
                  ),
                ),
                if (kind == 'recurring' && month != null)
                  hint('Busca los 12 meses que terminan en el mes elegido.'),
                if (kind == 'unassigned')
                  TextButton.icon(
                    onPressed: saving || loading
                        ? null
                        : () =>
                              open(CreditCardStatementsPage(card: widget.card)),
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('Abrir cortes y pagos'),
                  ),
                if (kind == 'recurring')
                  TextButton.icon(
                    onPressed: saving || loading
                        ? null
                        : () {
                            setState(() {
                              kind = 'cycles';
                              month = null;
                            });
                            load();
                          },
                    icon: const Icon(Icons.label_outline),
                    label: const Text(
                      'Elegir una compra para marcarla recurrente',
                    ),
                  ),
                if (saving || loading) const LinearProgressIndicator(),
                if (error != null)
                  card([
                    const Text(
                      'No se pudo completar la consulta. No se muestran totales supuestos.',
                    ),
                    SelectableText(error!),
                    TextButton(
                      onPressed: loading || saving
                          ? null
                          : () => load(next: rows.isNotEmpty),
                      child: const Text('Reintentar'),
                    ),
                  ]),
                GuideAnchor(
                  id: 'list',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!loading && error == null && rows.isEmpty)
                        hint(
                          'No hay registros que coincidan con esta revisión.',
                        ),
                      for (final row in rows) item(row),
                      if (more && !loading && error == null)
                        OutlinedButton(
                          onPressed: saving ? null : () => load(next: true),
                          child: const Text('Cargar 25 más'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _OrganizeCardMovement extends StatefulWidget {
  const _OrganizeCardMovement({
    required this.row,
    required this.statements,
    required this.repository,
  });
  final CardToolRow row;
  final List<CardToolRow> statements;
  final CardToolsRepository repository;
  @override
  State<_OrganizeCardMovement> createState() => _OrganizeCardMovementState();
}

class _OrganizeCardMovementState extends State<_OrganizeCardMovement> {
  late DateTime? posted = cardToolDate(widget.row['posted_on']);
  late String? statement = widget.row['cut_voided'] == true
      ? null
      : widget.row['billed_statement_id'] as String?;
  late final concept = TextEditingController(
    text: '${widget.row['recurring_label'] ?? ''}',
  );
  bool busy = false;
  String? error;
  @override
  void dispose() {
    concept.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repository.organize(
        widget.row,
        postedOn: posted,
        statement: statement,
        recurringLabel: concept.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.statements
        .where((s) => s['currency'] == widget.row['currency'])
        .toList();
    if (statement != null && !options.any((s) => s['id'] == statement))
      options.add({
        'id': statement,
        'closing_date': widget.row['confirmed_cut'],
      });
    return AlertDialog(
      title: const Text('Organizar movimiento'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${widget.row['title']}'),
              const SizedBox(height: AppSpace.md),
              const Text(
                'Solo cambia fechas de referencia, vínculo al corte y etiqueta recurrente. No modifica el importe, la fecha de compra ni los saldos.',
              ),
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate:
                              (posted ??
                                      cardToolDate(widget.row['date']) ??
                                      DateTime.now())
                                  .isAfter(DateTime.now())
                              ? DateTime.now()
                              : (posted ??
                                    cardToolDate(widget.row['date']) ??
                                    DateTime.now()),
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );
                        if (d != null && mounted) setState(() => posted = d);
                      },
                icon: const Icon(Icons.event_available),
                label: Text(
                  'Contabilización: ${posted == null ? 'Sin confirmar' : shortStatementDate(posted)}',
                ),
              ),
              if (posted != null)
                TextButton(
                  onPressed: busy ? null : () => setState(() => posted = null),
                  child: const Text('Quitar fecha de contabilización'),
                ),
              DropdownButtonFormField<String>(
                key: ValueKey(statement),
                initialValue: statement ?? '',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Corte confirmado por el banco',
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Sin confirmar / estimar'),
                  ),
                  for (final s in options)
                    DropdownMenuItem(
                      value: '${s['id']}',
                      child: Text(
                        'Corte ${shortStatementDate(s['closing_date'])}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (v) => setState(() => statement = v == '' ? null : v),
              ),
              if (widget.row['transaction_type'] == 'purchase' &&
                  widget.row['charge_kind'] != 'cash_advance') ...[
                const SizedBox(height: AppSpace.md),
                TextField(
                  controller: concept,
                  enabled: !busy,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Concepto recurrente (opcional)',
                    helperText:
                        'Mismo nombre para cobros del mismo servicio. Vacío quita la marca.',
                    helperMaxLines: 3,
                  ),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(
                          () => concept.text = '${widget.row['title']}',
                        ),
                  child: const Text('Usar descripción como concepto'),
                ),
              ],
              if (error != null)
                SelectableText(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Guardar organización'),
        ),
      ],
    );
  }
}
