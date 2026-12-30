import '../../core/design_tokens.dart';
import '../../data/finance_read_repository.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import '../credit_cards/credit_card_balances.dart';
import 'dashboard_models.dart';
import 'dashboard_visual_data.dart';

class WeeklyAccountsPanel extends StatefulWidget {
  const WeeklyAccountsPanel({
    super.key,
    required this.data,
    required this.currency,
    this.paymentsOnly = false,
  });
  final DashboardOverview data;
  final String currency;
  final bool paymentsOnly;
  @override
  State<WeeklyAccountsPanel> createState() => _WeeklyAccountsPanelState();
}

class _WeeklyAccountsPanelState extends State<WeeklyAccountsPanel> {
  String paymentSource = 'debt';
  WeeklyReadData? monthData;
  bool monthBusy = false;
  String? monthError;
  int monthRequest = 0;
  List<Map<String, dynamic>> get cashRows => monthBusy || monthError != null
      ? []
      : widget.paymentsOnly
      ? weeklyPaymentRows(
          monthData?.debts ?? widget.data.debtPayments,
          monthData?.cards ?? widget.data.creditCardTransactions,
          widget.data.debts,
          widget.data.creditCards,
          paymentSource,
        )
      : weeklyAccountRows(
          monthData?.transactions ?? widget.data.transactions,
          monthData?.debts ?? widget.data.debtPayments,
          widget.data.debts,
        );
  String choice = 'USD';
  DateTime? selectedMonth;
  Future<void> showBar(
    WeeklyAccountTotals week,
    String currency,
    bool income,
  ) async {
    final period = DashboardPeriod(week.start, week.end);
    final rows = weeklyBarMovements(
      period,
      cashRows,
      currency,
      income ? 'income' : 'expense',
    );
    final total = rows.fold<int>(
      0,
      (sum, tx) => sum + moneyCents(tx['amount']),
    );
    final accounts = {
      for (final a in widget.data.accounts) '${a['id']}': '${a['name']}',
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${widget.paymentsOnly
              ? 'Pagos'
              : income
              ? 'Entradas'
              : 'Salidas'} · ${period.label}',
        ),
        content: SizedBox(
          width: 680,
          height: MediaQuery.sizeOf(ctx).height * .55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${rows.length} movimientos · Total: ${formatMoneyCents(total, currency)}',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpace.md),
              Expanded(
                child: rows.isEmpty
                    ? const Center(
                        child: Text('No hay movimientos en esta barra.'),
                      )
                    : ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, index) => const Divider(),
                        itemBuilder: (context, index) {
                          final tx = rows[index];
                          final date = DateTime.parse(
                            '${tx['transaction_date']}',
                          ).toLocal();
                          final description = '${tx['description'] ?? ''}'
                              .trim();
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              description.isEmpty
                                  ? (income ? 'Entrada' : 'Salida')
                                  : description,
                            ),
                            subtitle: Text(
                              '${DashboardPeriod.dateLabel(date)} · ${accounts['${tx['account_id']}'] ?? 'Cuenta'}',
                            ),
                            trailing: Text(
                              formatRecordMoneyCents(
                                moneyCents(tx['amount']),
                                currency,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (!widget.data.period.isFullMonth) loadMonth(widget.data.period.start);
  }

  Future<void> loadMonth(DateTime month) async {
    final request = ++monthRequest;
    final base = widget.data.period;
    if (base.isFullMonth &&
        month.year == base.start.year &&
        month.month == base.start.month) {
      setState(() {
        monthData = null;
        monthBusy = false;
        monthError = null;
      });
      return;
    }
    setState(() {
      monthBusy = true;
      monthError = null;
    });
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) throw StateError('Inicia sesión nuevamente.');
      final result = await loadWeeklyMonth(uid, month);
      if (!mounted || request != monthRequest) return;
      setState(() {
        monthData = result;
        monthBusy = false;
      });
    } catch (e) {
      if (mounted && request == monthRequest)
        setState(() {
          monthBusy = false;
          monthError = '$e';
        });
    }
  }

  @override
  void didUpdateWidget(covariant WeeklyAccountsPanel old) {
    super.didUpdateWidget(old);
    if (old.data.period.start != widget.data.period.start) selectedMonth = null;
    if (old.data.loadedAt != widget.data.loadedAt) {
      loadMonth(selectedMonth ?? widget.data.period.start);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = choice;
    final month =
        selectedMonth ??
        DateTime(widget.data.period.start.year, widget.data.period.start.month);
    final period = DashboardPeriod.forMonth(month);
    final now = DateTime.now();
    final months = <DateTime>{
      month,
      for (var i = 0; i <= (now.year - 2000) * 12 + now.month + 11; i++)
        DateTime(2000, 1 + i),
    };
    for (final tx in cashRows) {
      final date = DateTime.tryParse('${tx['transaction_date']}')?.toLocal();
      if (date != null) months.add(DateTime(date.year, date.month));
    }
    final options = months.toList()..sort((a, b) => b.compareTo(a));
    const names = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    final buckets = weeklyAccountTotals(period, cashRows, currency);
    final income = buckets.fold<int>(0, (sum, b) => sum + b.income),
        expense = buckets.fold<int>(0, (sum, b) => sum + b.expense);
    final maxValue = buckets.fold<int>(
      1,
      (v, b) => math.max(v, math.max(b.income, b.expense)),
    );
    final colors = Theme.of(context).colorScheme;
    final teal = colors.primary;
    const orange = Color(0xffc76b16);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? AppSpace.md : AppSpace.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.paymentsOnly
                  ? 'Pagos a deudas y cuotas por semana'
                  : 'Entradas y salidas por semana',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpace.md),
            _PanelFilters(
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<DateTime>(
                    key: ValueKey(month),
                    initialValue: month,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Mes'),
                    items: [
                      for (final m in options)
                        DropdownMenuItem(
                          value: m,
                          child: Text('${names[m.month - 1]} ${m.year}'),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => selectedMonth = value);
                        loadMonth(value);
                      }
                    },
                  ),
                ),
                if (widget.paymentsOnly)
                  SizedBox(
                    width: 260,
                    child: DropdownButtonFormField<String>(
                      initialValue: paymentSource,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de pago',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'debt',
                          child: Text('Préstamos y cuotas'),
                        ),
                        DropdownMenuItem(
                          value: 'card',
                          child: Text('Tarjetas de crédito'),
                        ),
                        DropdownMenuItem(
                          value: 'all',
                          child: Text('Todos los pagos'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null)
                          setState(() => paymentSource = value);
                      },
                    ),
                  ),
                SizedBox(
                  width: 200,
                  child: SegmentedButton<String>(
                    expandedInsets: EdgeInsets.zero,
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: 'USD',
                        label: Text('USD', maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: 'NIO',
                        label: Text('C\$', maxLines: 1, softWrap: false),
                      ),
                    ],
                    selected: {currency},
                    onSelectionChanged: (v) => setState(() => choice = v.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            if (monthBusy) const LinearProgressIndicator(),
            if (monthError != null) ...[
              Text('No se pudo cargar el mes: $monthError'),
              TextButton(
                onPressed: () => loadMonth(month),
                child: const Text('Reintentar'),
              ),
            ],
            const Text('Cuentas y efectivo'),
            Text(period.label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: AppSpace.md),
            Wrap(
              spacing: AppSpace.lg,
              runSpacing: AppSpace.md,
              children: [
                if (!widget.paymentsOnly)
                  _metric(context, 'Entradas', income, currency, teal),
                _metric(
                  context,
                  widget.paymentsOnly ? 'Total pagado' : 'Salidas',
                  expense,
                  currency,
                  orange,
                ),
                if (!widget.paymentsOnly)
                  _metric(
                    context,
                    'Variación de dinero',
                    income - expense,
                    currency,
                    colors.onSurface,
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            LayoutBuilder(
              builder: (context, box) {
                final width = math.max(box.maxWidth, buckets.length * 150.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: width,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < buckets.length; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.sm,
                              ),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 200,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        for (final item in [
                                          if (!widget.paymentsOnly)
                                            (
                                              buckets[i].income,
                                              teal,
                                              'Entradas',
                                            ),
                                          (
                                            buckets[i].expense,
                                            orange,
                                            widget.paymentsOnly
                                                ? 'Pagos'
                                                : 'Salidas',
                                          ),
                                        ])
                                          Expanded(
                                            child: InkWell(
                                              onTap: () => showBar(
                                                buckets[i],
                                                currency,
                                                item.$3 == 'Entradas',
                                              ),
                                              child: Tooltip(
                                                message:
                                                    '${item.$3}: ${formatMoneyCents(item.$1, currency)}',
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal:
                                                            AppSpace.micro,
                                                      ),
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.end,
                                                    children: [
                                                      SizedBox(
                                                        height: 48,
                                                        child: Center(
                                                          child: Text(
                                                            formatAmountCents(
                                                              item.$1,
                                                            ),
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .bodySmall,
                                                            textAlign: TextAlign
                                                                .center,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(
                                                        height: AppSpace.sm,
                                                      ),
                                                      Container(
                                                        height: item.$1 <= 0
                                                            ? 2
                                                            : math.max(
                                                                2.0,
                                                                item.$1 /
                                                                    maxValue *
                                                                    140,
                                                              ),
                                                        decoration: BoxDecoration(
                                                          color: item.$2,
                                                          borderRadius:
                                                              const BorderRadius.vertical(
                                                                top:
                                                                    Radius.circular(
                                                                      5,
                                                                    ),
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const Divider(height: 12),
                                  Text(
                                    'Semana ${i + 1}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${buckets[i].start.day}/${buckets[i].start.month} – ${buckets[i].end.day}/${buckets[i].end.month}',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpace.md),
            Wrap(
              spacing: AppSpace.lg,
              runSpacing: AppSpace.sm,
              children: [
                if (!widget.paymentsOnly) _legend('Entradas', teal),
                _legend(widget.paymentsOnly ? 'Pagos' : 'Salidas', orange),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              widget.paymentsOnly
                  ? 'Pagos registrados desde cuentas y efectivo. Incluye capital, intereses y cargos; las cuotas vinculadas no se vuelven a sumar. Toca una barra para ver los pagos.'
                  : 'Toca una barra para ver sus movimientos. Las entradas incluyen depósitos, efectivo recibido de tarjetas y cobros de capital e intereses. Las salidas incluyen gastos, retiros y pagos completos de tarjetas y préstamos. Excluye transferencias entre tus cuentas. No equivale al resultado financiero ni duplica pagos vinculados.',
            ),
            if (income == 0 && expense == 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Text(
                  widget.paymentsOnly
                      ? 'No hay pagos registrados para este mes y moneda.'
                      : 'No hay ingresos ni gastos registrados para este rango y moneda.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _metric(
  BuildContext context,
  String label,
  int? value,
  String currency,
  Color color,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(label),
    Text(
      formatMoneyCents(value, currency),
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  ],
);
Widget _legend(String label, Color color) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
    const SizedBox(width: AppSpace.sm),
    Text(label),
  ],
);

class CardComparisonPanel extends StatefulWidget {
  const CardComparisonPanel({
    super.key,
    required this.data,
    required this.onOpen,
  });
  final DashboardOverview data;
  final VoidCallback onOpen;
  @override
  State<CardComparisonPanel> createState() => _CardComparisonPanelState();
}

class _CardComparisonPanelState extends State<CardComparisonPanel> {
  List<Map<String, dynamic>> holds = [], reserves = [];
  bool loading = true;
  String? error, selected;
  String currency = 'USD';
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant CardComparisonPanel old) {
    super.didUpdateWidget(old);
    if (old.data.loadedAt != widget.data.loadedAt) load();
  }

  Future<List<Map<String, dynamic>>> read(
    String table,
    String uid, {
    bool active = false,
  }) async {
    final result = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += 500) {
      var query = supabase.from(table).select().eq('user_id', uid);
      if (active) query = query.eq('status', 'active');
      final page = await query.order('id').range(offset, offset + 499);
      result.addAll(List<Map<String, dynamic>>.from(page));
      if (page.length < 500) break;
    }
    return result;
  }

  Future<void> load() async {
    final ticket = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) throw StateError('Inicia sesión nuevamente.');
      final rows = await Future.wait([
        read('credit_card_holds', uid, active: true),
        read('credit_card_statements', uid),
      ]);
      if (supabase.auth.currentUser?.id != uid)
        throw StateError('La sesión cambió.');
      if (mounted && ticket == request)
        setState(() {
          holds = rows[0];
          reserves = cardBonifiableReservations(rows[1]);
          loading = false;
        });
    } catch (e) {
      if (mounted && ticket == request)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  Widget _usageRow(BuildContext context, CardUsageVisual v) {
    final colors = Theme.of(context).colorScheme;
    final teal = colors.primary;
    const amber = Color(0xffd49718);
    final exceeded = v.available != null && v.available! < 0;
    final limit = v.limit ?? 0;
    final processed = limit > 0 && v.used != null
        ? (v.used! / limit).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final floating = limit > 0 && v.pending != null
        ? (v.pending! / limit).clamp(0.0, 1 - processed).toDouble()
        : 0.0;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                comparisonCardLabel(v.card),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(
              v.ratio == null
                  ? 'Por revisar'
                  : '${(v.ratio! * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: exceeded ? colors.error : colors.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Container(height: 10, color: colors.surfaceContainerHighest),
                Container(
                  height: 10,
                  width: box.maxWidth * processed,
                  color: exceeded ? colors.error : teal,
                ),
                Positioned(
                  left: box.maxWidth * processed,
                  child: Container(
                    height: 10,
                    width: box.maxWidth * floating,
                    color: amber,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    final metrics = [
      ('Límite', v.limit, colors.onSurface),
      ('Uso procesado', v.used, colors.onSurface),
      ('Flotantes', v.pending, amber),
      ('Disponible estimado', v.available, exceeded ? colors.error : teal),
    ];
    Widget figures() => LayoutBuilder(
      builder: (context, box) {
        final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final count = box.maxWidth >= 640 * textScale
            ? 4
            : box.maxWidth >= 320 * textScale
            ? 2
            : 1;
        final width = (box.maxWidth - 16 * (count - 1)) / count;
        return Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.md,
          children: [
            for (final m in metrics)
              SizedBox(
                width: width,
                child: _metric(context, m.$1, m.$2, currency, m.$3),
              ),
          ],
        );
      },
    );
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        border: Border.all(
          color: exceeded
              ? colors.error.withValues(alpha: .4)
              : colors.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) =>
                box.maxWidth >=
                    1100 * (MediaQuery.textScalerOf(context).scale(16) / 16)
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 4, child: heading),
                      const SizedBox(width: AppSpace.xl),
                      Expanded(flex: 7, child: figures()),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      heading,
                      const SizedBox(height: AppSpace.md),
                      figures(),
                    ],
                  ),
          ),
          if (v.used == null || v.available == null)
            const Padding(
              padding: EdgeInsets.only(top: AppSpace.sm),
              child: Text(
                'Revisa la tasa de la tarjeta o los movimientos pendientes de clasificar.',
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visuals = [
      for (final c in widget.data.creditCards.where(
        (c) => c['is_active'] == true,
      ))
        CardUsageVisual(
          c,
          [...widget.data.creditCardTransactions, ...reserves],
          holds,
          currency,
        ),
    ]..sort(compareCardVisualLimits);
    final cards = visuals.map((v) => v.card).toList();
    final validSelection = cards.any((c) => '${c['id']}' == selected)
        ? selected
        : null;
    final shown = visuals.where(
      (v) => validSelection == null || '${v.card['id']}' == validSelection,
    );
    final colors = Theme.of(context).colorScheme;
    final teal = colors.primary;
    const amber = Color(0xffd49718);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? AppSpace.md : AppSpace.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Comparación de tarjetas',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Situación actual · Usa la tasa configurada en cada tarjeta',
            ),
            const SizedBox(height: AppSpace.md),
            _PanelFilters(
              children: [
                SizedBox(
                  width: 360,
                  child: DropdownButtonFormField<String>(
                    initialValue: validSelection ?? 'all',
                    key: ValueKey(validSelection),
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tarjeta'),
                    items: [
                      const DropdownMenuItem(
                        value: 'all',
                        child: Text('Todas las tarjetas'),
                      ),
                      for (final c in cards)
                        DropdownMenuItem(
                          value: '${c['id']}',
                          child: Text(
                            comparisonCardLabel(c),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) =>
                        setState(() => selected = v == 'all' ? null : v),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: SegmentedButton<String>(
                    expandedInsets: EdgeInsets.zero,
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: 'USD',
                        label: Text('USD', maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: 'NIO',
                        label: Text('C\$', maxLines: 1, softWrap: false),
                      ),
                    ],
                    selected: {currency},
                    onSelectionChanged: (v) =>
                        setState(() => currency = v.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            if (loading)
              const LinearProgressIndicator()
            else if (error != null) ...[
              Text(error!),
              TextButton(onPressed: load, child: const Text('Reintentar')),
            ] else if (cards.isEmpty)
              const Text('No hay tarjetas activas para comparar.')
            else ...[
              for (final visual in shown) _usageRow(context, visual),
              Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                children: [
                  _legend('Procesado', teal),
                  _legend('Flotantes', amber),
                  _legend('Disponible', colors.surfaceContainerHighest),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              const Text(
                'Los flotantes reservan límite. El uso respeta los cargos excluidos del límite y las reservas bonificables de la tarjeta.',
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.onOpen,
                child: const Text('Ver tarjetas'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps filters aligned and readable within the actual panel width.
class _PanelFilters extends StatelessWidget {
  const _PanelFilters({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final stacked = constraints.maxWidth < 600 * scale;
      return Wrap(
        spacing: AppSpace.md,
        runSpacing: AppSpace.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final child in children)
            if (child is SizedBox)
              SizedBox(
                width: stacked
                    ? constraints.maxWidth
                    : math.min(
                        (child.width ?? constraints.maxWidth) *
                            math.max(1.0, scale),
                        constraints.maxWidth,
                      ),
                child: child.child,
              )
            else
              child,
        ],
      );
    },
  );
}
