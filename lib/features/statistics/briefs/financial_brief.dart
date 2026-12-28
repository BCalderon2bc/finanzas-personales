import 'package:flutter/material.dart';
import '../../../core/supabase_client.dart';
import '../../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../../utils/money.dart';
import '../../../widgets/app_motion.dart';
import '../../accounts/accounts_page.dart';
import '../../planning/planning_logic.dart';
import '../../planning/planning_page.dart';
import '../../planning/movement_review_page.dart';
import '../../reliability/money_review_page.dart';
import '../../transactions/transactions_page.dart';
import '../../credit_cards/credit_cards_page.dart';
import '../../receivable_loans/receivable_loans_page.dart';
import '../statistics_page.dart';
import '../insights/insight_logic.dart';
import '../insights/insight_repository.dart';
import 'brief_logic.dart';

class FinancialBrief extends StatefulWidget {
  const FinancialBrief({
    super.key,
    required this.kind,
    required this.repository,
    required this.revision,
    this.initialCurrency = 'USD',
    this.snapshot,
    this.selectedAccounts,
    this.onRefresh,
    this.onBorrower,
    this.selectedCardId,
    this.selectedCardLabel,
  });
  final String kind, initialCurrency;
  final String? selectedCardId, selectedCardLabel;
  final InsightRepository repository;
  final Object revision;
  final Map<String, dynamic>? snapshot;
  final Set<String>? selectedAccounts;
  final Future<void> Function()? onRefresh;
  final ValueChanged<String>? onBorrower;
  @override
  State<FinancialBrief> createState() => _FinancialBriefState();
}

class _FinancialBriefState extends State<FinancialBrief> {
  late DateTime month;
  late String currency;
  late Future<InsightRow> future;
  final extra = <InsightRow>[];
  int localRevision = 0;
  bool annualCosts = false;
  bool extended = false;
  bool moreBusy = false;
  String? moreError;
  @override
  void initState() {
    super.initState();
    month = insightMonth(DateTime.now());
    currency = widget.initialCurrency;
    widget.repository.addListener(reload);
    fetch();
  }

  @override
  void dispose() {
    widget.repository.removeListener(reload);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FinancialBrief old) {
    super.didUpdateWidget(old);
    if (old.repository != widget.repository) {
      old.repository.removeListener(reload);
      widget.repository.addListener(reload);
    }
    if (old.initialCurrency != widget.initialCurrency ||
        old.kind != widget.kind) {
      currency = widget.initialCurrency;
    }
    if (old.revision != widget.revision ||
        old.initialCurrency != widget.initialCurrency ||
        old.snapshot != widget.snapshot ||
        old.kind != widget.kind) {
      fetch();
    }
  }

  void reload() {
    if (mounted) setState(fetch);
  }

  void fetch() {
    localRevision++;
    extended = false;
    moreBusy = false;
    extra.clear();
    moreError = null;
    future = widget.snapshot != null
        ? Future.value(widget.snapshot)
        : widget.repository.load(
            switch (widget.kind) {
              'until_income' || 'next_month' => 'planning',
              'changes' => 'comparison',
              'annual_cards' => annualCosts ? 'annual_cards' : 'monthly_cards',
              _ => widget.kind,
            },
            month,
            currency,
            widget.revision,
          );
  }

  Future<void> refresh() async {
    if (widget.onRefresh != null)
      await widget.onRefresh!();
    else
      widget.repository.clear();
  }

  Future<void> open(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) await refresh();
  }

  String money(int n, [String? cur]) => formatMoneyCents(n, cur ?? currency);
  Widget note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: 1.45,
      ),
    ),
  );
  Widget value(String label, String amount, {VoidCallback? action}) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(
      amount,
      style: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
    trailing: action == null ? null : const Icon(Icons.chevron_right),
    onTap: action,
  );
  Widget button(String label, VoidCallback action) => Align(
    alignment: Alignment.centerLeft,
    child: OutlinedButton(onPressed: action, child: Text(label)),
  );
  Future<void> chooseMonth() async {
    final day = await showDatePicker(
      context: context,
      initialDate: month,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (day != null && mounted)
      setState(() {
        month = insightMonth(day);
        fetch();
      });
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 8),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.kind == 'annual_cards' && widget.selectedCardId != null
                      ? 'Cuánto cuesta mantener esta tarjeta'
                      : briefTitles[widget.kind]!,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: refresh,
                tooltip: 'Actualizar resumen',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (!['review', 'collections', 'annual_cards'].contains(widget.kind))
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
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
                if (['income_use', 'growth'].contains(widget.kind))
                  OutlinedButton(
                    onPressed: chooseMonth,
                    child: Text(insightMonthLabel(month)),
                  ),
              ],
            ),
          if (widget.kind == 'annual_cards')
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Mes')),
                    ButtonSegment(value: true, label: Text('Año')),
                  ],
                  selected: {annualCosts},
                  onSelectionChanged: (selection) => setState(() {
                    annualCosts = selection.first;
                    fetch();
                  }),
                ),
                OutlinedButton(
                  onPressed: chooseMonth,
                  child: Text(
                    annualCosts
                        ? 'Año ${month.year}'
                        : insightMonthLabel(month),
                  ),
                ),
              ],
            ),
          if (widget.kind == 'collections')
            button(insightMonthLabel(month), chooseMonth),
          FutureBuilder<InsightRow>(
            future: future,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done)
                return const Padding(
                  padding: EdgeInsets.all(18),
                  child: LinearProgressIndicator(),
                );
              if (s.hasError)
                return button('No se pudo cargar. Reintentar', refresh);
              try {
                return contents(s.data!);
              } catch (_) {
                return note(
                  'No se pudo verificar el resultado. Revisa las fechas y los importes antes de interpretarlo.',
                );
              }
            },
          ),
        ],
      ),
    ),
  );
  Widget contents(InsightRow data) => switch (widget.kind) {
    'until_income' => untilIncome(data),
    'changes' => changes(data),
    'review' => review(data),
    'income_use' => incomeUse(data),
    'growth' => growth(data),
    'annual_cards' => annual(data),
    'collections' => collections(data),
    _ => nextMonth(data),
  };
  Widget untilIncome(InsightRow data) {
    final selected = {
      for (final a in insightRows(data['accounts']))
        if (a['is_active'] != false && a['account_type'] != 'investment')
          '${a['id']}',
    };
    final p = projectCash(data, selected, currency),
        today = planDate(data['today']);
    final days = DateTime.utc(p.cutoff.year, p.cutoff.month, p.cutoff.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays
        .clamp(1, 366);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p.noIncome) ...[
          note(
            'No hay un próximo ingreso previsto en esta moneda. Configura su fecha e importe; mientras tanto, el cálculo existente usa 30 días como referencia.',
          ),
          button(
            'Configurar ingreso previsto',
            () => open(const PlanningPage()),
          ),
        ] else
          note(
            'Hasta ${planDateText(p.cutoff)} · $days días. El ingreso previsto todavía no se suma al dinero actual.',
          ),
        value(
          p.unknown > 0
              ? 'Disponible parcial: hay importes por definir'
              : 'Disponible después de reservas',
          money(p.available),
        ),
        if (!p.noIncome && p.unknown == 0)
          value(
            'Referencia diaria aproximada',
            money(p.available > 0 ? p.available ~/ days : 0),
          ),
        value('Saldo de cuentas activas', money(p.balance)),
        value('Reservado para metas', money(p.reserved)),
        value('Compromisos hasta la fecha', money(p.commitments)),
        if (p.available < 0)
          note(
            'Las reservas y compromisos superan el saldo. No se presenta una cantidad positiva para gastar.',
          ),
        if (p.unknown > 0)
          note(
            '${p.unknown} compromisos sin importe conocido. La cifra disponible no garantiza cobertura.',
          ),
        button(
          'Revisar cuentas y previsiones',
          () => open(const PlanningPage()),
        ),
      ],
    );
  }

  Widget changes(InsightRow data) {
    final c = insightTotals(data, true), p = insightTotals(data, false);
    final rows = insightRows(data['categories'])
        .where((r) => moneyCents(r['current']) != moneyCents(r['previous']))
        .take(3);
    String delta(int n) => '${n > 0 ? '+' : ''}${money(n)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          'Mes actual hasta hoy frente a los mismos días del anterior. Usa tasas de cada movimiento o la general.',
        ),
        if (c.skipped + p.skipped > 0)
          note(
            'Comparación incompleta: faltan tasas en ${c.skipped + p.skipped} aportes.',
          ),
        value('Cambio de ingresos', delta(c.income - p.income)),
        value('Cambio del gasto neto', delta(c.expense - p.expense)),
        for (final r in rows)
          value(
            '${r['name']}',
            delta(moneyCents(r['current']) - moneyCents(r['previous'])),
          ),
        if (p.income == 0 && p.expense == 0)
          note(
            'El período anterior no tiene importes registrados para comparar; no significa que no hayas tenido actividad real.',
          ),
        button(
          'Ver comparación y movimientos',
          () => open(const StatisticsPage(initialInsight: 'comparison')),
        ),
      ],
    );
  }

  Widget review(InsightRow data) {
    final r = Map<String, dynamic>.from(data['review'] as Map),
        issues = insightRows(r['rows']),
        accounts = insightRows(data['accounts']);
    final duplicate = issues.where((r) => r['kind'] == 'duplicate').length,
        category = issues.where((r) => r['kind'] == 'category').length,
        conversion = issues.where((r) => r['kind'] == 'conversion').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        value(
          'Cuentas activas sin conciliación coincidente',
          '${accounts.length}',
          action: () => open(const AccountsPage()),
        ),
        if (accounts.isNotEmpty)
          ExpansionTile(
            title: const Text('Ver cuentas por conciliar'),
            children: [
              for (final a in accounts)
                value(
                  '${a['name']} · ${a['currency']}',
                  formatMoneyCents(
                    moneyCents(a['balance']),
                    '${a['currency']}',
                  ),
                  action: () =>
                      open(AccountsPage(initialAccountId: '${a['id']}')),
                ),
            ],
          ),
        value(
          'Avisos visibles del mes actual',
          '${r['has_more'] == true ? 'Al menos ' : ''}${issues.length}',
          action: () => open(MovementReviewPage(initialMonth: month)),
        ),
        note(
          'En la página consultada: $duplicate posibles duplicados, $category sin categoría, $conversion conversiones por revisar. Son avisos, no errores confirmados; un movimiento puede tener varios.',
        ),
        if (r['has_more'] == true)
          note(
            'Hay más avisos. Abre la revisión para continuar; estas cantidades no son el total de cada tipo.',
          ),
        if (accounts.isEmpty && issues.isEmpty)
          note(
            'No se encontraron pendientes en estas comprobaciones. No sustituye revisar el banco.',
          ),
        button(
          'Revisar movimientos',
          () => open(MovementReviewPage(initialMonth: month)),
        ),
        button(
          'Revisar cifras y cierre mensual',
          () => open(MoneyReviewPage(initialMonth: month)),
        ),
      ],
    );
  }

  Widget incomeUse(InsightRow data) {
    final groups = insightRows(data['groups']), t = cashUseTotals(groups);
    final labels = {
      'income': 'Ingresos recibidos',
      'deposit': 'Depósitos y cobros',
      'expense': 'Gastos pagados desde cuentas',
      'withdrawal': 'Retiros registrados',
      'card_payment': 'Pagos de tarjetas',
      'debt_payment': 'Pagos de préstamos (capital y costos)',
      'transfer': 'Transferencias enviadas',
      'transfer_in': 'Transferencias recibidas',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          'Flujo de cuentas en moneda original $currency. No atribuye cada gasto a un ingreso específico. El capital de préstamos se informa por separado; el pago de tarjeta se cuenta como salida sin volver a sumar sus compras.',
        ),
        value('Entradas recibidas', money(t.incoming)),
        value('Salidas sin transferencias internas', money(t.outgoing)),
        value('Variación neta del dinero', money(t.variation)),
        for (final r in groups)
          value(
            labels['${r['kind']}'] ?? 'Movimiento por revisar',
            money(moneyCents(r['amount'])),
          ),
        value(
          'Capital pagado de préstamos (incluido en las salidas)',
          money(moneyCents(data['debt_principal'])),
        ),
        value(
          'Ingresos financieros del período',
          money(moneyCents(data['financial_income'])),
        ),
        value(
          'Ahorro reservado actualmente (no gasto nuevo)',
          money(moneyCents(data['reserve'])),
        ),
        note(
          'La variación es el cambio del dinero, no el saldo final ni ahorro ganado. Las transferencias entre monedas pueden tener lados en monedas diferentes. Las metas son una reserva actual: no se restan otra vez del flujo del mes. No existe una asignación automática de tus ingresos a cada compra.',
        ),
        button('Abrir movimientos', () => open(const TransactionsPage())),
      ],
    );
  }

  Widget nextMonth(InsightRow data) {
    final p = nextMonthLoad(data, currency, selected: widget.selectedAccounts);
    final next = DateTime(
      planDate(data['today']).year,
      planDate(data['today']).month + 1,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          '${insightMonthLabel(next)} · moneda original. Se incluyen compromisos sin cuenta asignada y las previsiones de las cuentas seleccionadas.',
        ),
        value('Cuotas, préstamos y cortes registrados', money(p.registered)),
        value('Previsiones manuales de gastos (estimadas)', money(p.estimated)),
        value('Ingresos previstos (estimados)', money(p.income)),
        value(
          'Diferencia prevista de ingresos menos pagos',
          money(p.income - p.registered - p.estimated),
        ),
        if (p.unknown > 0)
          note(
            '${p.unknown} compromisos no tienen importe. La diferencia es parcial.',
          ),
        note(
          'No equivale al saldo proyectado: no suma el dinero actual. Los ingresos previstos no están cobrados. Gastos fijos y suscripciones se gestionan aparte y no se suman aquí. Revisa los imprevistos y evita duplicar cuotas con previsiones manuales.',
        ),
        for (final e in p.events.take(6))
          value(
            '${e['title']} · ${planDateText(planDate(e['due_date']))}',
            e['amount'] == null
                ? 'Por definir'
                : money(moneyCents(e['amount'])),
          ),
        if (p.events.length > 6)
          ExpansionTile(
            title: Text('Ver los ${p.events.length - 6} compromisos restantes'),
            children: [
              for (final e in p.events.skip(6))
                value(
                  '${e['title']} · ${planDateText(planDate(e['due_date']))}',
                  e['amount'] == null
                      ? 'Por definir'
                      : money(moneyCents(e['amount'])),
                ),
            ],
          ),
        if (widget.snapshot == null)
          button(
            'Abrir disponible y proyección',
            () => open(const PlanningPage()),
          ),
      ],
    );
  }

  Widget growth(InsightRow data) {
    final first = DateTime.parse('${data['from_month']}');
    final rows = insightRows(data['rows']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          'Tres meses completos: ${insightMonthLabel(first)} a ${insightMonthLabel(DateTime.parse('${data['until_month']}'))}. Solo categorías con aumento en ambos pasos, hasta diez. Tasas propias o general, devoluciones restadas una vez.',
        ),
        if ((data['skipped'] as num) > 0)
          note(
            '${data['skipped']} aportes sin tasa. Sus categorías no se señalan como tendencia.',
          ),
        if (rows.isEmpty)
          note(
            'No hay categorías con crecimiento continuo verificable en estos tres meses.',
          ),
        for (final r in rows) ...[
          value(
            '${r['name']}',
            '${money(moneyCents(r['first']))} → ${money(moneyCents(r['middle']))} → ${money(moneyCents(r['last']))}',
          ),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < 3; i++)
                TextButton(
                  onPressed: () => showAppMotionDialog<void>(
                    context: context,
                    builder: (_) => _GrowthDetail(
                      category: '${r['name']}',
                      month: DateTime(first.year, first.month + i),
                      currency: currency,
                    ),
                  ),
                  child: Text(
                    insightMonthLabel(DateTime(first.year, first.month + i)),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget annual(InsightRow data) {
    final rows = insightRows(data['rows'])
        .where(
          (r) =>
              widget.selectedCardId == null ||
              '${r['id']}' == widget.selectedCardId,
        )
        .toList();
    final ids = rows.map((r) => '${r['id']}').toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          '${annualCosts ? 'Comparación anual' : 'Comparación mensual desde ${data['from']}'} hasta ${data['through']} frente a ${annualCosts ? 'el año anterior' : '${data['prior_from']}'} hasta ${data['prior_through']}. Importes originales separados por moneda; son cargos registrados, no aplicación de pagos. Las membresías deben clasificarse: no se deducen del nombre.',
        ),
        if (rows.isEmpty)
          note(
            widget.selectedCardId == null
                ? 'No hay intereses, seguros ni comisiones registrados en estos períodos.'
                : 'Esta tarjeta no tiene intereses, seguros ni comisiones registrados en estos períodos.',
          ),
        for (final id in ids) ...[
          Text(
            widget.selectedCardLabel ??
                '${rows.firstWhere((r) => r['id'] == id)['name']} · ${rows.firstWhere((r) => r['id'] == id)['reference'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final cur in ['USD', 'NIO']) ...[
            if (rows.any((r) => r['id'] == id && r['currency'] == cur))
              Builder(
                builder: (context) {
                  final matching = rows.where(
                    (r) => r['id'] == id && r['currency'] == cur,
                  );
                  final current = matching.fold<int>(
                    0,
                    (n, r) => planningSum(n, moneyCents(r['current'])),
                  );
                  final previous = matching.fold<int>(
                    0,
                    (n, r) => planningSum(n, moneyCents(r['previous'])),
                  );
                  return value(
                    'Costo total · $cur',
                    'Actual ${money(current, cur)} · Anterior ${money(previous, cur)} · Diferencia ${money(current - previous, cur)}',
                  );
                },
              ),
            for (final kind in [
              'interest',
              'insurance',
              'membership',
              'fees',
            ]) ...[
              if (rows.any(
                (r) =>
                    r['id'] == id && r['currency'] == cur && r['kind'] == kind,
              ))
                Builder(
                  builder: (context) {
                    final r = rows.firstWhere(
                      (r) =>
                          r['id'] == id &&
                          r['currency'] == cur &&
                          r['kind'] == kind,
                    );
                    return value(
                      '${{'interest': 'Intereses', 'insurance': 'Seguro', 'membership': 'Membresía / anualidad', 'fees': 'Otras comisiones o sin clasificar'}[kind]} · $cur',
                      'Actual ${money(moneyCents(r['current']), cur)} · Anterior ${money(moneyCents(r['previous']), cur)}',
                    );
                  },
                ),
            ],
          ],
          if (widget.selectedCardId == null)
            button(
              'Abrir tarjeta y detalle',
              () => open(CreditCardsPage(initialCardId: id)),
            ),
          const Divider(),
        ],
      ],
    );
  }

  Widget collections(InsightRow data) {
    final rows = [...insightRows(data['rows']), ...extra];
    final more = !extended ? data['has_more'] == true : collectionMore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        note(
          'Capital e intereses cobrados en ${insightMonthLabel(month)}; pendiente y vencido actuales. Cada persona se agrupa por nombre y moneda del préstamo. Si son personas distintas con el mismo nombre, usa nombres diferentes.',
        ),
        for (final r in rows) ...[
          value(
            '${r['name']} · ${r['currency']}',
            'Pendiente: ${r['pending'] == null ? 'Por revisar' : money(moneyCents(r['pending']), '${r['currency']}')}',
          ),
          Text(
            'Capital recuperado en el mes: ${money(moneyCents(r['period_paid']), '${r['currency']}')}',
          ),
          Text(
            'Capital recuperado histórico: ${money(moneyCents(r['recovered']), '${r['currency']}')}',
          ),
          Text(
            'Intereses del mes: ${money(moneyCents(r['interest']), '${r['currency']}')}',
          ),
          Text(
            'Vencido: ${r['overdue'] == null ? 'Por revisar' : money(moneyCents(r['overdue']), '${r['currency']}')}',
          ),
          if ((r['issues'] as num) > 0)
            note(
              'Hay conversiones incompletas: pendiente o intereses requieren revisión.',
            ),
          button(
            'Ver préstamos de esta persona',
            () => widget.onBorrower != null
                ? widget.onBorrower!('${r['name']}')
                : open(const ReceivableLoansPage()),
          ),
          const Divider(),
        ],
        if (rows.isEmpty) note('No hay préstamos por cobrar registrados.'),
        if (moreError != null) note(moreError!),
        if (more)
          OutlinedButton(
            onPressed: moreBusy
                ? null
                : () => loadMore(rows.last['key'] as String),
            child: Text(moreBusy ? 'Cargando…' : 'Cargar 25 más'),
          ),
      ],
    );
  }

  bool collectionMore = false;
  Future<void> loadMore(String key) async {
    final token = localRevision;
    setState(() {
      moreBusy = true;
      moreError = null;
    });
    try {
      final uid = productivityUser();
      final raw = await supabase.rpc(
        'app_collection_brief_v1',
        params: {
          'p_today': insightDay(DateTime.now()),
          'p_month': insightDay(month),
          'p_after': key,
          'p_offset': DateTime.now().timeZoneOffset.inMinutes,
        },
      );
      checkProductivityUser(uid);
      if (mounted && token == localRevision)
        setState(() {
          final d = Map<String, dynamic>.from(raw as Map);
          extra.addAll(insightRows(d['rows']));
          extended = true;
          collectionMore = d['has_more'] == true;
          moreBusy = false;
        });
    } catch (_) {
      if (mounted && token == localRevision)
        setState(() {
          moreError = 'No se pudo continuar. Reintenta.';
          moreBusy = false;
        });
    }
  }
}

class _GrowthDetail extends StatefulWidget {
  const _GrowthDetail({
    required this.category,
    required this.month,
    required this.currency,
  });
  final String category, currency;
  final DateTime month;
  @override
  State<_GrowthDetail> createState() => _GrowthDetailState();
}

class _GrowthDetailState extends State<_GrowthDetail> {
  final rows = <InsightRow>[];
  InsightRow? cursor;
  bool busy = false, more = false, error = false;
  int? total;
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
      final uid = productivityUser();
      final raw = await supabase.rpc(
        'app_growing_expense_detail_v1',
        params: {
          'p_category': widget.category,
          'p_month': insightDay(widget.month),
          'p_currency': widget.currency,
          'p_offset': widget.month.timeZoneOffset.inMinutes,
          'p_cursor': cursor,
        },
      );
      checkProductivityUser(uid);
      if (mounted)
        setState(() {
          final d = Map<String, dynamic>.from(raw as Map);
          rows.addAll(insightRows(d['rows']));
          more = d['has_more'] == true;
          total = moneyCents(d['total']);
          busy = false;
          if (rows.isNotEmpty)
            cursor = {'date': rows.last['date'], 'key': rows.last['key']};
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
    title: Text('${widget.category} · ${insightMonthLabel(widget.month)}'),
    content: SizedBox(
      width: 620,
      height: MediaQuery.sizeOf(context).height * .6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (total != null)
            Text('Gasto neto: ${formatMoneyCents(total!, widget.currency)}'),
          const Text('Las filas conservan su moneda original.'),
          if (busy) const LinearProgressIndicator(),
          if (error)
            TextButton(onPressed: load, child: const Text('Reintentar')),
          Expanded(
            child: ListView.builder(
              itemCount: rows.length + (more ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == rows.length)
                  return TextButton(
                    onPressed: busy ? null : load,
                    child: const Text('Cargar 25 más'),
                  );
                final r = rows[i];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${r['title']}'),
                  subtitle: Text(
                    '${DateTime.parse('${r['date']}').toLocal()}\n${formatMoneyCents(moneyCents(r['amount']), '${r['currency']}')}\nEquivalente: ${r['converted'] == null ? 'Sin tasa' : formatMoneyCents(moneyCents(r['converted']), widget.currency)}',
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
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}
