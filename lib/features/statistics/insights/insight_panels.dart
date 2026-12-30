import '../../../core/design_tokens.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/app_theme.dart' show primaryColor, appMuted;
import '../../../utils/money.dart';
import '../../../widgets/adaptive_layout.dart';
import '../../../widgets/app_motion.dart';
import '../../credit_cards/credit_card_summary_logic.dart';
import '../../credit_cards/credit_card_summary_dialog.dart';
import '../../credit_cards/credit_card_balances.dart';
import '../../credit_cards/credit_card_face.dart' show cardBankName;
import '../../credit_cards/credit_cards_page.dart';
import '../../transactions/transactions_page.dart';
import '../../debts/debt_payments_page.dart';
import '../../tools/networth_page.dart';
import '../../reliability/money_review_page.dart';
import 'insight_logic.dart';
import 'insight_repository.dart';
import 'insight_details.dart';

const _green = Color(0xFF397455), _red = Color(0xFFB13D32);

/// Los siete paneles comparten repositorio; cada panel solicita solo su fuente.
class InsightPanel extends StatefulWidget {
  const InsightPanel({
    super.key,
    required this.kind,
    required this.repository,
    required this.revision,
    this.initialMonth,
    this.initialCurrency = 'USD',
  });
  final String kind, initialCurrency;
  final InsightRepository repository;
  final Object revision;
  final DateTime? initialMonth;
  @override
  State<InsightPanel> createState() => _InsightPanelState();
}

class _InsightPanelState extends State<InsightPanel> {
  late DateTime month;
  late String currency;
  late Future<InsightRow> future;
  String? entity;
  @override
  void initState() {
    super.initState();
    widget.repository.addListener(reload);
    month = insightMonth(widget.initialMonth ?? DateTime.now());
    if (month.isAfter(DateTime.now())) month = insightMonth(DateTime.now());
    currency = widget.initialCurrency;
    fetch();
  }

  void reload() {
    if (mounted) setState(fetch);
  }

  @override
  void dispose() {
    widget.repository.removeListener(reload);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InsightPanel old) {
    super.didUpdateWidget(old);
    if (old.repository != widget.repository) {
      old.repository.removeListener(reload);
      widget.repository.addListener(reload);
      fetch();
    }
    if (old.kind != widget.kind) {
      entity = null;
      fetch();
    } else if (old.revision != widget.revision ||
        old.initialCurrency != widget.initialCurrency) {
      if (old.initialCurrency != widget.initialCurrency)
        currency = widget.initialCurrency;
      fetch();
    }
  }

  void fetch() => future = widget.repository.load(
    widget.kind,
    month,
    currency,
    widget.revision,
  );
  Future<void> chooseMonth() async {
    final day = await showDatePicker(
      context: context,
      initialDate: month,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Elige cualquier día del mes',
    );
    if (day != null && mounted)
      setState(() {
        month = insightMonth(day);
        fetch();
      });
  }

  void refresh() {
    widget.repository.clear();
  }

  Future<void> open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) refresh();
  }

  void details({DateTime? day}) => showAppMotionDialog<void>(
    context: context,
    builder: (_) => InsightDetails(
      repository: widget.repository,
      month: month,
      currency: currency,
      day: day,
    ),
  );
  void explain() => showAppMotionDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Cómo se calcula'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Text(insightExplanation(widget.kind)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
  String money(int amount, [String? cur]) =>
      formatMoneyCents(amount, cur ?? currency);
  String change(int amount) => '${amount > 0 ? '+' : ''}${money(amount)}';
  Widget metric(String label, String value, {Color? color}) => Container(
    padding: const EdgeInsets.all(AppSpace.md),
    decoration: BoxDecoration(
      color: (color ?? primaryColor).withValues(alpha: .06),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: appMuted)),
        const SizedBox(height: AppSpace.sm),
        Text(
          value,
          style: TextStyle(
            fontSize: AppType.heading,
            fontWeight: FontWeight.w700,
            color: color ?? primaryColor,
          ),
        ),
      ],
    ),
  );
  Widget metrics(List<Widget> children) =>
      AdaptiveColumns(minColumnWidth: 170, maxColumns: 3, children: children);
  Widget line(
    String label,
    String value, {
    VoidCallback? onTap,
    Color? color,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: false,
    title: Text(label),
    subtitle: Text(
      value,
      style: TextStyle(
        fontSize: AppType.section,
        color: color,
        fontWeight: FontWeight.w700,
      ),
    ),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    onTap: onTap,
  );
  Widget note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
    child: Text(text, style: TextStyle(color: appMuted)),
  );
  Widget bars(List<(String, int, Color)> rows) {
    final max = rows.fold<int>(1, (v, r) => math.max(v, r.$2.abs()));
    return Column(
      children: [
        for (final (label, amount, color) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: AppSpace.md,
                  children: [
                    Text(label),
                    Text(
                      money(amount),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                LinearProgressIndicator(
                  value: amount.abs() / max,
                  minHeight: 9,
                  color: color,
                  backgroundColor: color.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(5),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: EdgeInsets.all(
        compactLayout(context) ? AppSpace.md : AppSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  insightTitles[widget.kind]!,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: refresh,
                icon: const Icon(Icons.refresh),
                tooltip: 'Actualizar este resumen',
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (widget.kind != 'card')
            Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: chooseMonth,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(insightMonthLabel(month)),
                ),
                if (widget.kind != 'bridge')
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'USD', label: Text('USD')),
                      ButtonSegment(value: 'NIO', label: Text('C\$')),
                    ],
                    selected: {currency},
                    onSelectionChanged: (s) => setState(() {
                      currency = s.first;
                      fetch();
                    }),
                  ),
              ],
            ),
          if ({'comparison', 'calendar', 'closing'}.contains(widget.kind))
            note(
              'Del 1 al ${insightThrough(month, DateTime.now()).day} · filtro propio de este resumen',
            ),
          FutureBuilder<InsightRow>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done)
                return const Padding(
                  padding: EdgeInsets.all(AppSpace.lg),
                  child: LinearProgressIndicator(),
                );
              if (snapshot.hasError)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No pudimos cargar este resumen. Actualiza o vuelve a intentarlo.',
                    ),
                    TextButton(
                      onPressed: refresh,
                      child: const Text('Reintentar'),
                    ),
                  ],
                );
              final data = snapshot.data!;
              try {
                return switch (widget.kind) {
                  'bridge' => bridge(data),
                  'card' => card(data),
                  'comparison' => comparison(data),
                  'wealth' => wealth(data),
                  'costs' => costs(data),
                  'calendar' => calendar(data),
                  _ => closing(data),
                };
              } catch (e) {
                return Text(
                  'No se pudo verificar este cálculo. Actualiza y revisa los datos antes de interpretar el resultado.',
                );
              }
            },
          ),
          const Divider(height: 26),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: explain,
              icon: const Icon(Icons.info_outline),
              label: const Text('Ver cómo se calcula'),
            ),
          ),
        ],
      ),
    ),
  );
  Widget comparison(InsightRow data) {
    final c = insightTotals(data, true), p = insightTotals(data, false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        metrics([
          metric('Ingresos', money(c.income), color: _green),
          metric('Gastos netos', money(c.expense), color: _red),
          metric('Resultado', money(c.income - c.expense)),
        ]),
        note(
          'Comparación: ${data['prior_from']} a ${data['prior_through']}. Las tasas son las de cada movimiento o la general.',
        ),
        if (c.skipped + p.skipped > 0)
          note(
            'Comparación incompleta: ${c.skipped + p.skipped} aportes sin tasa. Revisa la conversión antes de comparar.',
          ),
        bars([
          ('Ingresos anteriores', p.income, _green.withValues(alpha: .5)),
          ('Ingresos actuales', c.income, _green),
          ('Gastos anteriores', p.expense, _red.withValues(alpha: .5)),
          ('Gastos actuales', c.expense, _red),
        ]),
        line(
          'Cambio del resultado',
          change((c.income - c.expense) - (p.income - p.expense)),
        ),
        const Text(
          'Categorías que explican el cambio del gasto',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final r
            in insightRows(data['categories'])
                .where(
                  (r) => moneyCents(r['current']) != moneyCents(r['previous']),
                )
                .take(5))
          line(
            '${r['name']}',
            change(moneyCents(r['current']) - moneyCents(r['previous'])),
          ),
        OutlinedButton(
          onPressed: details,
          child: const Text('Ver movimientos del mes actual'),
        ),
      ],
    );
  }

  Widget calendar(InsightRow data) {
    final c = insightTotals(data, true), days = insightRows(data['days']);
    final byDay = {for (final r in days) '${r['day']}': r};
    final count = DateTime(month.year, month.month + 1, 0).day,
        offset = month.weekday - 1;
    final maxAmount = days.fold<int>(
      1,
      (v, r) => math.max(
        v,
        moneyCents(r['income']).abs() + moneyCents(r['expense']).abs(),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        metrics([
          metric('Ingresos', money(c.income), color: _green),
          metric('Gastos netos', money(c.expense), color: _red),
          metric('Resultado', money(c.income - c.expense)),
        ]),
        if (c.skipped > 0)
          note('${c.skipped} aportes sin tasa. Los totales están incompletos.'),
        const SizedBox(height: AppSpace.md),
        Row(
          children: [
            for (final day in ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 6 * 4) / 7;
            return Wrap(
              spacing: AppSpace.micro,
              runSpacing: AppSpace.micro,
              children: [
                for (var i = 0; i < ((count + offset + 6) ~/ 7) * 7; i++)
                  SizedBox(
                    width: width,
                    height: math.max(
                      56,
                      MediaQuery.textScalerOf(context).scale(46),
                    ),
                    child: Builder(
                      builder: (context) {
                        final d = i - offset + 1;
                        if (d < 1 || d > count) return const SizedBox.shrink();
                        final date = DateTime(month.year, month.month, d),
                            r = byDay[insightDay(date)];
                        final income = moneyCents(r?['income'] ?? 0),
                            expense = moneyCents(r?['expense'] ?? 0);
                        final hasRows = r != null;
                        final enabled = !date.isAfter(
                          insightThrough(month, DateTime.now()),
                        );
                        final tint = expense > income ? _red : _green;
                        return Tooltip(
                          message: enabled
                              ? '${insightDay(date)} · ingresos ${money(income)} · gastos netos ${money(expense)}'
                              : 'Fecha futura',
                          child: Material(
                            color: !hasRows
                                ? Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerLow
                                : tint.withValues(
                                    alpha:
                                        .06 +
                                        .2 *
                                            ((income.abs() + expense.abs()) /
                                                maxAmount),
                                  ),
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: enabled ? () => details(day: date) : null,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$d',
                                    style: TextStyle(
                                      color: enabled ? null : appMuted,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpace.sm),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (income != 0)
                                        const Icon(
                                          Icons.circle,
                                          size: 7,
                                          color: _green,
                                        ),
                                      if (income != 0 && expense != 0)
                                        const SizedBox(width: AppSpace.micro),
                                      if (expense != 0)
                                        const Icon(
                                          Icons.circle,
                                          size: 7,
                                          color: _red,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
        note(
          'Toca una fecha para ver el detalle. Verde: ingresos; rojo: gastos o devoluciones. Mayor intensidad = mayor actividad. No representa el saldo disponible.',
        ),
      ],
    );
  }

  Widget bridge(InsightRow data) {
    final review = Map<String, dynamic>.from(data['review'] as Map),
        accounts = insightRows(review['accounts']);
    if (accounts.isEmpty)
      return note('Crea una cuenta para explicar sus cambios de saldo.');
    final selected =
        accounts.where((r) => r['account_id'] == entity).firstOrNull ??
        accounts.first;
    final id = '${selected['account_id']}', cur = '${selected['currency']}';
    final start = moneyCents(selected['start_balance']),
        incoming = moneyCents(selected['incoming']),
        outgoing = moneyCents(selected['outgoing']),
        end = moneyCents(selected['end_balance']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.sm),
        DropdownButtonFormField<String>(
          key: ValueKey('account-$id'),
          initialValue: id,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Cuenta · moneda original',
          ),
          items: [
            for (final a in accounts)
              DropdownMenuItem(
                value: '${a['account_id']}',
                child: Text(
                  '${a['name']} · ${a['currency']}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => entity = v),
        ),
        const SizedBox(height: AppSpace.md),
        metrics([
          metric('Saldo al iniciar el mes', money(start, cur)),
          metric(
            'Variación',
            money(incoming - outgoing, cur),
            color: incoming >= outgoing ? _green : _red,
          ),
          metric('Saldo al terminar el mes', money(end, cur)),
        ]),
        if ((selected['invalid'] as num? ?? 0) > 0)
          note(
            'Hay movimientos con tipo o moneda inválidos. Revisa la cuenta antes de interpretar el saldo.',
          ),
        const SizedBox(height: AppSpace.md),
        _Waterfall(
          values: [start, incoming, -outgoing, end],
          labels: const ['Inicio', 'Entradas', 'Salidas', 'Final'],
          currency: cur,
        ),
        for (final r in insightRows(
          data['groups'],
        ).where((r) => r['account_id'] == id))
          line(
            bridgeLabels['${r['kind']}'] ?? 'Movimiento por revisar',
            money(moneyCents(r['amount']), cur),
          ),
        note(
          'Incluye todo el mes, también registros con fecha futura. Entradas y salidas incluyen transferencias, cobros y pagos de capital. No equivalen al resultado de ingresos menos gastos.',
        ),
        OutlinedButton(
          onPressed: () => open(TransactionsPage(initialAccountId: id)),
          child: const Text('Abrir historial completo de la cuenta'),
        ),
      ],
    );
  }

  Widget card(InsightRow data) {
    final cards = insightRows(data['cards']);
    if (cards.isEmpty) return note('No tienes tarjetas registradas.');
    final selected =
        cards.where((r) => r['id'] == entity).firstOrNull ?? cards.first;
    final id = '${selected['id']}', cur = '${selected['currency']}';
    final movements = insightRows(data['movements']);
    final s = buildCardSummary(selected, movements);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('card-$id'),
          initialValue: id,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Tarjeta'),
          items: [
            for (final c in cards)
              DropdownMenuItem(
                value: '${c['id']}',
                child: Text(
                  '${cardBankName(c)} · ${c['card_reference'] ?? c['name']}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => entity = v),
        ),
        const SizedBox(height: AppSpace.md),
        metrics([
          metric('Límite', money(s.limit, cur)),
          metric(
            'Uso del límite',
            s.used == null ? 'Revisar tasa' : money(s.used!, cur),
          ),
          metric(
            'Disponible estimado',
            s.available == null ? 'Revisar tasa' : money(s.available!, cur),
            color: (s.available ?? 0) < 0 ? _red : _green,
          ),
        ]),
        if (s.used != null && s.limit > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: LinearProgressIndicator(
              value: (s.used! / s.limit).clamp(0.0, 1.0),
              minHeight: 12,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        note(
          'Situación actual · base del límite $cur · tasa del límite: C\$${selected['limit_exchange_rate'] ?? 'sin configurar'} / \$1',
        ),
        for (final c in s.currencies) ...[
          line(
            'Deuda procesada · ${c.currency}',
            money(c.processed, c.currency),
          ),
          line(
            'Flotantes activos · ${c.currency}',
            money(c.pending, c.currency),
          ),
          line(
            'Reservas bonificables · ${c.currency}',
            money(c.reserved, c.currency),
          ),
          line(
            'Base para uso del límite · ${c.currency}',
            formatMoneyCents(
              cardBalance(selected, movements, c.currency, forLimit: true),
              c.currency,
            ),
          ),
        ],
        note(
          'La base del límite considera cargos excluidos y saldos a favor. No conviertas solo la deuda procesada para comparar con el banco. Este disponible es estimado.',
        ),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            OutlinedButton(
              onPressed: () =>
                  showCreditCardSummaryDialog(context, selected, movements),
              child: const Text('Ver cálculo y valores exactos'),
            ),
            TextButton(
              onPressed: () => open(CreditCardsPage(initialCardId: id)),
              child: const Text('Abrir tarjeta'),
            ),
          ],
        ),
      ],
    );
  }

  Widget wealth(InsightRow data) {
    final current = Map<String, dynamic>.from(data['current'] as Map),
        history = insightRows(data['history']);
    final points = [
      for (final r in history) moneyCents((r['data'] as Map)['net']),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          'Importes originales en $currency, sin sumar la otra moneda. Actual corresponde a hoy; la gráfica muestra capturas de los últimos seis meses hasta el mes elegido.',
        ),
        metric('Patrimonio actual', money(moneyCents(current['net']))),
        if (history.isEmpty)
          note(
            'Todavía no hay capturas en este rango. Guarda tu situación actual para empezar la evolución; no se inventan saldos anteriores.',
          )
        else ...[
          const SizedBox(height: AppSpace.md),
          _HistoryLine(
            values: points,
            labels: [for (final r in history) '${r['day']}'],
            currency: currency,
          ),
          for (final r in history)
            line(
              'Captura ${r['day']}',
              money(moneyCents((r['data'] as Map)['net'])),
              onTap: () => snapshotDetail(r),
            ),
        ],
        for (final e in const {
          'cash': 'Cuentas y efectivo',
          'assets': 'Bienes estimados',
          'receivable': 'Capital por cobrar',
          'people': 'Saldo neto con personas',
          'cards': 'Saldo de tarjetas (se resta)',
          'loans': 'Capital de préstamos (se resta)',
        }.entries)
          line(e.value, money(moneyCents(current[e.key]))),
        OutlinedButton(
          onPressed: () => open(const NetworthPage()),
          child: const Text('Guardar situación y consultar patrimonio'),
        ),
      ],
    );
  }

  void snapshotDetail(InsightRow row) => showAppMotionDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text('Patrimonio · ${row['day']}'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in const {
                'cash': 'Cuentas',
                'assets': 'Bienes estimados',
                'receivable': 'Por cobrar',
                'people': 'Personas',
                'cards': 'Tarjetas (se resta)',
                'loans': 'Préstamos (se resta)',
                'net': 'Patrimonio',
              }.entries)
                line(e.value, money(moneyCents((row['data'] as Map)[e.key]))),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
  Widget costs(InsightRow data) {
    final rows = insightRows(data['rows']);
    final sums = {
      for (final k in ['principal', 'interest', 'insurance', 'fee'])
        k: rows.fold<int>(0, (v, r) => v + moneyCents(r[k] ?? 0)),
    };
    final principal = sums['principal']!,
        cost = sums['interest']! + sums['insurance']! + sums['fee']!,
        total = principal + cost;
    final skipped = rows.fold<int>(
      0,
      (v, r) => v + ((r['skipped'] as num?)?.toInt() ?? 0),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.md),
        metrics([
          metric('Total pagado', money(total)),
          metric('Capital reducido', money(principal), color: _green),
          metric('Intereses y cargos', money(cost), color: _red),
        ]),
        if (skipped > 0)
          note(
            'Hay $skipped pagos sin conversión o con desglose inconsistente. El resultado requiere revisión.',
          ),
        if (rows.isEmpty) note('No hay pagos de préstamos en este período.'),
        bars([
          ('Capital', principal, _green),
          ('Intereses', sums['interest']!, _red),
          ('Seguro', sums['insurance']!, primaryColor),
          ('Otras comisiones', sums['fee']!, Colors.amber.shade800),
        ]),
        if (total > 0)
          note(
            'De cada ${money(moneyCents(100))} pagados, ${money((principal * moneyCents(100) / total).round())} redujeron capital.',
          ),
        for (final r in rows)
          line(
            '${r['name']}',
            'Capital ${money(moneyCents(r['principal'] ?? 0))} · Costos ${money(moneyCents(r['interest'] ?? 0) + moneyCents(r['insurance'] ?? 0) + moneyCents(r['fee'] ?? 0))}',
            onTap: () => open(DebtPaymentsPage(debtId: '${r['debt_id']}')),
          ),
        note(
          'Cada préstamo abre su historial completo en moneda original. El seguro se separa de los cargos, sin sumarlo dos veces.',
        ),
      ],
    );
  }

  Widget closing(InsightRow data) {
    final c = insightTotals(data, true);
    final categories =
        insightRows(
          data['categories'],
        ).where((r) => moneyCents(r['current']) > 0).toList()..sort(
          (a, b) =>
              moneyCents(b['current']).compareTo(moneyCents(a['current'])),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        metrics([
          metric('Ingresos', money(c.income), color: _green),
          metric('Gastos netos', money(c.expense), color: _red),
          metric('Resultado', money(c.income - c.expense)),
        ]),
        if (c.skipped > 0)
          note('Resumen incompleto: ${c.skipped} aportes sin tasa.'),
        note(
          'Resumen actualizado · no indica que el mes esté cerrado. ${insightThrough(month, DateTime.now()).day < DateTime(month.year, month.month + 1, 0).day ? 'El mes está en curso.' : ''}',
        ),
        FutureBuilder<InsightRow>(
          future: widget.repository.load(
            'bridge',
            month,
            currency,
            widget.revision,
          ),
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return note(
                'No se pudo consultar la conciliación. Abre Revisar y cerrar mes para reintentar.',
              );
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final accounts = insightRows(
              (snapshot.data!['review'] as Map)['accounts'],
            );
            final checked = accounts
                .where((r) => r['reconciled'] == true)
                .length;
            return note(
              '$checked de ${accounts.length} cuentas conciliadas al final del mes. ${accounts.length - checked} por revisar.',
            );
          },
        ),
        const Text(
          'Mayores gastos netos',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bars([
          for (final r in categories.take(5))
            ('${r['name']}', moneyCents(r['current']), _red),
        ]),
        note(
          'Guarda una fotografía y revisa las conciliaciones en Revisar y cerrar mes. Las modificaciones posteriores no alteran una fotografía guardada.',
        ),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            OutlinedButton(
              onPressed: () => open(MoneyReviewPage(initialMonth: month)),
              child: const Text('Revisar y cerrar mes'),
            ),
            TextButton(
              onPressed: details,
              child: const Text('Ver movimientos'),
            ),
          ],
        ),
      ],
    );
  }
}

class _HistoryLine extends StatelessWidget {
  const _HistoryLine({
    required this.values,
    required this.labels,
    required this.currency,
  });
  final List<int> values;
  final List<String> labels;
  final String currency;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(12) / 12,
      );
      final slots = math.max(1, (box.maxWidth / (90 * scale)).floor());
      return SizedBox(
        height: 240 * scale,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, values.length - 1).toDouble(),
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 94 * scale,
                  getTitlesWidget: (v, m) => Text(
                    formatMoneyCents((v * moneyScale).round(), currency),
                    style: const TextStyle(fontSize: AppType.caption),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: math
                      .max(1, ((labels.length - 1) / slots).ceil())
                      .toDouble(),
                  reservedSize: 32 * scale,
                  getTitlesWidget: (v, m) {
                    final i = v.round();
                    return i >= 0 && i < labels.length
                        ? Text(
                            labels[i].substring(5),
                            style: const TextStyle(fontSize: AppType.caption),
                          )
                        : const SizedBox.shrink();
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                      '${labels[s.x.round()]}\n${formatMoneyCents(values[s.x.round()], currency)}',
                      const TextStyle(color: Colors.white),
                    ),
                ],
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < values.length; i++)
                    FlSpot(i.toDouble(), values[i] / moneyScale),
                ],
                color: primaryColor,
                barWidth: 3,
                isCurved: false,
                belowBarData: BarAreaData(
                  show: true,
                  color: primaryColor.withValues(alpha: .08),
                ),
              ),
            ],
          ),
          duration: Duration.zero,
        ),
      );
    },
  );
}

class _Waterfall extends StatelessWidget {
  const _Waterfall({
    required this.values,
    required this.labels,
    required this.currency,
  });
  final List<int> values;
  final List<String> labels;
  final String currency;
  @override
  Widget build(BuildContext context) {
    final ends = [
      values[0],
      values[0] + values[1],
      values[0] + values[1] + values[2],
      values[3],
    ];
    final starts = [0, values[0], values[0] + values[1], 0];
    final max =
        math.max(1, [...ends, ...starts].reduce(math.max)).toDouble() /
        moneyScale;
    final min =
        math.min(0, [...ends, ...starts].reduce(math.min)).toDouble() /
        moneyScale;
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: BarChart(
            BarChartData(
              maxY: max * 1.12,
              minY: min < 0 ? min * 1.12 : 0,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(show: false),
              barTouchData: BarTouchData(enabled: false),
              barGroups: [
                for (var i = 0; i < 4; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        fromY: starts[i] / moneyScale,
                        toY: ends[i] / moneyScale,
                        width: 36,
                        color: i == 0 || i == 3
                            ? primaryColor
                            : i == 1
                            ? _green
                            : _red,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ],
                  ),
              ],
            ),
            duration: Duration.zero,
          ),
        ),
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.sm,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < 4; i++)
              Text(
                '${labels[i]}\n${formatMoneyCents(values[i], currency)}',
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ],
    );
  }
}
