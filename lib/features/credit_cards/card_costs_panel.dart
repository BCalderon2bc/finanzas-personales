import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../../widgets/app_motion.dart';
import 'card_cost_repository.dart';

class CardCostsPanel extends StatefulWidget {
  const CardCostsPanel({super.key, required this.cardId});
  final String cardId;
  @override
  State<CardCostsPanel> createState() => _CardCostsPanelState();
}

class _CardCostsPanelState extends State<CardCostsPanel> {
  CardCostRow? data;
  bool busy = false, failed = false;
  String period = 'month', currency = 'all';
  DateTimeRange? custom;
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant CardCostsPanel old) {
    super.didUpdateWidget(old);
    if (old.cardId != widget.cardId) {
      custom = null;
      period = 'month';
      load();
    }
  }

  Future<void> load() async {
    final token = ++request;
    setState(() {
      busy = true;
      failed = false;
      data = null;
    });
    try {
      final result = await loadCardCosts(
        widget.cardId,
        from: custom?.start,
        through: custom?.end,
      );
      if (mounted && token == request)
        setState(() {
          data = result;
          busy = false;
        });
    } catch (_) {
      if (mounted && token == request)
        setState(() {
          busy = false;
          failed = true;
        });
    }
  }

  Future<void> chooseRange() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange:
          custom ??
          DateTimeRange(start: DateTime(today.year, today.month), end: today),
    );
    if (range != null && mounted) {
      custom = range;
      period = 'custom';
      await load();
    }
  }

  List<String> get currencies =>
      currency == 'all' ? ['USD', 'NIO'] : [currency];
  CardCostRow periodData(String key) => cardCostRows(
    data?['periods'],
  ).firstWhere((r) => r['key'] == key, orElse: () => {});
  int total(List<CardCostRow> rows, String kind, String cur) => rows
      .where(
        (r) =>
            (r['kind'] == kind || kind == 'bonifiable') && r['currency'] == cur,
      )
      .fold<int>(0, (sum, r) => sum + moneyCents(r['amount']));
  void openDetail(String kind, String key, String cur, {bool pending = false}) {
    final p = periodData(key);
    final rows = pending
        ? cardCostRows(data!['reserved'])
        : cardCostRows(p['rows']);
    showAppMotionDialog<void>(
      context: context,
      builder: (_) => _CardCostDetail(
        cardId: widget.cardId,
        kind: kind,
        currency: cur,
        from: pending ? null : p['from'] as String?,
        until: pending ? null : p['until'] as String?,
        expected: total(rows, kind, cur),
      ),
    );
  }

  Widget amountLine(
    String label,
    String kind,
    String key, {
    bool pending = false,
  }) {
    final rows = pending
        ? cardCostRows(data!['reserved'])
        : cardCostRows(periodData(key)['rows']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: AppType.body,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final cur in currencies)
                OutlinedButton(
                  onPressed: () => openDetail(kind, key, cur, pending: pending),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatMoneyCents(total(rows, kind, cur), cur),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: AppType.body,
                        ),
                      ),
                      const SizedBox(width: AppSpace.micro),
                      const Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: .035),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.price_change_outlined),
            const SizedBox(width: AppSpace.sm),
            const Expanded(
              child: Text(
                'Intereses y cargos',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              onPressed: busy ? null : load,
              tooltip: 'Actualizar intereses y cargos',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const Text(
          'Cargos registrados, no aplicación de pagos a intereses. Toca un importe para ver sus movimientos.',
        ),
        const SizedBox(height: AppSpace.md),
        DropdownButtonFormField<String>(
          initialValue: currency,
          decoration: const InputDecoration(labelText: 'Moneda original'),
          items: const [
            DropdownMenuItem(
              value: 'all',
              child: Text('Ambas · totales separados'),
            ),
            DropdownMenuItem(value: 'USD', child: Text('Dólares · USD')),
            DropdownMenuItem(value: 'NIO', child: Text('Córdobas · NIO')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => currency = v);
          },
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(AppSpace.md),
            child: LinearProgressIndicator(),
          ),
        if (failed)
          TextButton(
            onPressed: load,
            child: const Text('No se pudo cargar el resumen. Reintentar'),
          ),
        if (data != null) ...[
          const SizedBox(height: AppSpace.sm),
          amountLine('Intereses · este mes', 'interest', 'month'),
          amountLine('Intereses · este año', 'interest', 'year'),
          amountLine(
            'Intereses · todo el historial hasta hoy',
            'interest',
            'all',
          ),
          const Divider(height: 24),
          const Text(
            'Desglose del período',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final entry in const {
                'month': 'Este mes',
                'year': 'Este año',
                'all': 'Todo el historial',
              }.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: period == entry.key,
                  onSelected: (_) => setState(() => period = entry.key),
                ),
              ActionChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text(
                  period == 'custom'
                      ? '${cardCostDay(custom!.start)} – ${cardCostDay(custom!.end)}'
                      : 'Personalizar fechas',
                ),
                onPressed: chooseRange,
              ),
            ],
          ),
          amountLine('Intereses cobrados', 'interest', period),
          amountLine('Seguros', 'insurance', period),
          amountLine(
            'Comisiones · incluye comisión de retiros',
            'fees',
            period,
          ),
          const Divider(height: 24),
          amountLine(
            'Bonificables pendientes · situación actual',
            'bonifiable',
            'all',
            pending: true,
          ),
          const Text(
            'Los pendientes pueden bonificarse: se muestran aparte y no se suman a intereses cobrados. Incluye reservas de cortes archivados que siguen pendientes. Los pagos y devoluciones no integran estos cargos; una devolución no se atribuye automáticamente a intereses. Solo se incluyen registros hasta hoy, sin convertir ni sumar monedas.',
            style: TextStyle(fontSize: AppType.caption, height: 1.5),
          ),
        ],
      ],
    ),
  );
}

class _CardCostDetail extends StatefulWidget {
  const _CardCostDetail({
    required this.cardId,
    required this.kind,
    required this.currency,
    required this.expected,
    this.from,
    this.until,
  });
  final String cardId, kind, currency;
  final String? from, until;
  final int expected;
  @override
  State<_CardCostDetail> createState() => _CardCostDetailState();
}

class _CardCostDetailState extends State<_CardCostDetail> {
  final rows = <CardCostRow>[];
  bool busy = false, more = false, error = false;
  CardCostRow? cursor;
  int? serverTotal;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = false;
    });
    try {
      final result = await loadCardCostDetail(
        widget.cardId,
        widget.kind,
        widget.currency,
        from: widget.from,
        until: widget.until,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        rows.addAll(cardCostRows(result['rows']));
        more = result['has_more'] == true;
        busy = false;
        serverTotal = cardCostRows(
          result['totals'],
        ).fold<int>(0, (s, r) => s + moneyCents(r['amount']));
        if (rows.isNotEmpty)
          cursor = {'date': rows.last['date'], 'id': rows.last['id']};
      });
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(
      horizontal: AppSpace.md,
      vertical: AppSpace.lg,
    ),
    title: Text(cardCostLabels[widget.kind]!),
    content: SizedBox(
      width: 620,
      height: MediaQuery.sizeOf(context).height * .58,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Total: ${formatMoneyCents(serverTotal ?? widget.expected, widget.currency)} · moneda original',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (widget.kind == 'bonifiable')
            const Text(
              'Reservas pendientes actuales; no significa intereses pagados.',
            ),
          if (serverTotal != null && serverTotal != widget.expected)
            const Text(
              'Los datos cambiaron. Cierra el detalle y actualiza el resumen.',
            ),
          if (busy) const LinearProgressIndicator(),
          if (error)
            TextButton(
              onPressed: load,
              child: const Text('No se pudo cargar. Reintentar'),
            ),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length + (more ? 1 : 0),
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, i) {
                if (i == rows.length)
                  return OutlinedButton(
                    onPressed: busy ? null : load,
                    child: const Text('Cargar 25 más'),
                  );
                final row = rows[i];
                final day = DateTime.parse('${row['date']}').toLocal();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row['description']}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(cardCostDay(day)),
                      Text(
                        formatMoneyCents(
                          moneyCents(row['amount']),
                          '${row['currency']}',
                        ),
                        style: const TextStyle(
                          fontSize: AppType.section,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (moneyCents(row['amount']) !=
                          moneyCents(row['original_amount']))
                        Text(
                          'Comisión incluida en un retiro total de ${formatMoneyCents(moneyCents(row['original_amount']), '${row['currency']}')}. El capital no se cuenta como costo.',
                        ),
                      if ('${row['reference']}'.isNotEmpty)
                        Text('${row['reference']}'),
                    ],
                  ),
                );
              },
            ),
          ),
          if (!busy && !error && rows.isEmpty)
            const Text('No hay cargos de este tipo en el período.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}
