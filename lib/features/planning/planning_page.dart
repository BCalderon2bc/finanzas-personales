import '../../widgets/adaptive_layout.dart';
import '../../widgets/responsive_app_bar.dart';
import '../statistics/briefs/financial_brief.dart';
import '../statistics/insights/insight_repository.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/app_theme.dart' show appMuted, primaryColor;
import '../../utils/money.dart';
import '../../widgets/app_motion.dart';
import 'planning_logic.dart';
import 'planning_repository.dart';
import 'planning_form_dialog.dart';

class PlanningPage extends StatefulWidget {
  const PlanningPage({super.key, this.goalsOnly = false});
  final bool goalsOnly;
  @override
  State<PlanningPage> createState() => _PlanningPageState();
}

class _PlanningPageState extends State<PlanningPage>
    with SingleTickerProviderStateMixin {
  final briefRepository = InsightRepository();
  late final TabController tabs;
  Map<String, dynamic>? snapshot;
  String? error;
  bool loading = true, saving = false;
  int revision = 0;
  String currency = 'USD';
  Set<String> selected = {};
  @override
  void initState() {
    super.initState();
    tabs = TabController(length: widget.goalsOnly ? 1 : 2, vsync: this);
    tabs.addListener(changeTab);
    load();
  }

  void changeTab() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    briefRepository.dispose();
    revision++;
    tabs.removeListener(changeTab);
    tabs.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> rows(String key) => [
    for (final r in snapshot?[key] ?? []) Map<String, dynamic>.from(r as Map),
  ];
  Future<void> load() async {
    final token = ++revision;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = widget.goalsOnly
          ? await loadGoalsOnly()
          : await loadPlanning();
      if (!mounted || token != revision) return;
      setState(() {
        if (snapshot == null)
          selected = {
            for (final a in result['accounts'] as List)
              if (a['is_active'] != false && a['account_type'] != 'investment')
                '${a['id']}',
          };
        snapshot = result;
        selected = selected.intersection({
          for (final a in result['accounts'] as List) '${a['id']}',
        });
        loading = false;
      });
    } catch (e) {
      if (mounted && token == revision)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  void message(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
  }

  Future<void> edit(bool goal, [Map<String, dynamic>? old]) async {
    final result = await showAppMotionDialog<bool>(
      context: context,
      builder: (_) =>
          PlanningFormDialog(goal: goal, accounts: rows('accounts'), old: old),
    );
    if (result == true && mounted) {
      showAppSuccess(context, goal ? 'Meta guardada.' : 'Previsión guardada.');
      await load();
    }
  }

  Future<void> action(
    bool goal,
    Map<String, dynamic> old,
    String choice,
  ) async {
    if (saving) return;
    if (choice == 'edit') {
      await edit(goal, old);
      return;
    }
    final table = goal ? 'app_saving_goals' : 'app_cash_plans';
    final completed = goal ? old['archived'] == true : old['completed'] == true;
    final confirmed = await showAppMotionDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          choice == 'delete'
              ? 'Eliminar ${goal ? 'meta' : 'previsión'}'
              : completed
              ? 'Volver a activar'
              : goal
              ? 'Archivar meta'
              : 'Marcar como realizado',
        ),
        content: Text(
          choice == 'delete'
              ? 'Solo se eliminará este registro de planificación. No se tocarán cuentas ni movimientos.'
              : goal
              ? 'Archivar libera la reserva de esta meta en el disponible. No mueve dinero.'
              : 'Confirma que ya registraste el movimiento real en su cuenta. Esta acción solo cambia la previsión; no crea ingresos ni gastos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => saving = true);
    try {
      if (choice == 'delete')
        await deletePlanningRow(table, old);
      else
        await savePlanningRow(table, {
          goal ? 'archived' : 'completed': !completed,
        }, old);
      if (mounted) {
        showAppSuccess(context, 'Planificación actualizada.');
        await load();
      }
    } catch (e) {
      message(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget menu(bool goal, Map<String, dynamic> r) => PopupMenuButton<String>(
    enabled: !saving,
    onSelected: (v) => action(goal, r, v),
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'edit', child: Text('Editar')),
      PopupMenuItem(
        value: 'toggle',
        child: Text(
          (goal ? r['archived'] : r['completed']) == true
              ? 'Reactivar'
              : goal
              ? 'Archivar'
              : 'Marcar realizado',
        ),
      ),
      const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
    ],
  );
  Widget metric(String label, int units, {bool prominent = false}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: TextStyle(color: appMuted)),
          const SizedBox(height: 6),
          Text(
            formatBalanceMoneyCents(units, currency),
            style: TextStyle(
              fontSize: prominent ? 30 : 22,
              fontWeight: FontWeight.w700,
              color: balanceDisplayUnits(units) < 0
                  ? Theme.of(context).colorScheme.error
                  : primaryColor,
            ),
          ),
        ],
      ),
    ),
  );
  Widget notice(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    child: Text(text, style: TextStyle(color: appMuted, height: 1.4)),
  );
  @override
  Widget build(BuildContext context) => GuideScope(
    topic: widget.goalsOnly ? 'planning_goals' : 'planning_cash',
    ready: !loading && error == null,
    child: Scaffold(
      appBar: responsiveAppBar(
        context,
        title: GuideAnchor(
          id: 'title',
          child: Text(
            widget.goalsOnly ? 'Metas de ahorro' : 'Disponible y proyección',
          ),
        ),
        actions: [
          AppHelpButton(
            topic: widget.goalsOnly ? 'planning_goals' : 'planning_cash',
          ),
          IconButton(
            onPressed: loading || saving ? null : load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
        bottom: widget.goalsOnly
            ? null
            : TabBar(
                controller: tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  Tab(text: 'Disponible'),
                  Tab(text: 'Proyección'),
                ],
              ),
      ),
      bottomNavigationBar:
          compactLayout(context) && snapshot != null && !loading && !saving
          ? GuideAnchor(
              id: 'controls',
              child: CompactActionBar(
                label: widget.goalsOnly ? 'Nueva meta' : 'Nueva previsión',
                onPressed: () => edit(widget.goalsOnly),
              ),
            )
          : null,
      floatingActionButton:
          compactLayout(context) || snapshot == null || loading || saving
          ? null
          : GuideAnchor(
              id: 'controls',
              child: FloatingActionButton.extended(
                onPressed: () => edit(widget.goalsOnly),
                icon: const Icon(Icons.add),
                label: Text(
                  widget.goalsOnly ? 'Nueva meta' : 'Nueva previsión',
                ),
              ),
            ),
      body: GuideAnchor(
        id: 'results',
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error!),
                      TextButton(
                        onPressed: load,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: widget.goalsOnly
                      ? goals()
                      : TabBarView(
                          controller: tabs,
                          children: [cash(false), cash(true)],
                        ),
                ),
              ),
      ),
    ),
  );
  Widget cash(bool forecast) {
    late final CashProjection p;
    try {
      p = projectCash(snapshot!, selected, currency);
    } catch (e) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('No se pudo calcular la previsión: $e'),
          TextButton(
            onPressed: () => setState(() => selected = {}),
            child: const Text('Limpiar selección de cuentas'),
          ),
        ],
      );
    }
    final today = planDate(snapshot!['today']);
    final until = forecast
        ? DateTime(today.year, today.month, today.day + 30)
        : p.cutoff;
    final shownEvents = p.events
        .where((e) => !planDate(e['due_date']).isAfter(until))
        .toList();
    final known = shownEvents.where((e) => e['amount'] != null).toList();
    final unknown = shownEvents.where((e) => e['amount'] == null).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        notice(
          'Gastos fijos y suscripciones se gestionan aparte y no se suman aquí. Se conservan tus previsiones manuales; revisa que no repitan una cuota o pago registrado.',
        ),
        if (!forecast)
          ExpansionTile(
            title: const Text('Próximo mes: pagos e ingresos previstos'),
            children: [
              FinancialBrief(
                kind: 'next_month',
                repository: briefRepository,
                revision: revision,
                snapshot: snapshot,
                selectedAccounts: selected,
                initialCurrency: currency,
                onRefresh: load,
              ),
            ],
          ),
        notice(
          forecast
              ? 'Estimación de hoy a 30 días. No incluye gastos imprevistos ni movimientos futuros que todavía no hayas programado.'
              : 'Lo que puedes usar después de reservar compromisos hasta tu próximo ingreso previsto. No suma ese ingreso hasta que lo registres realmente.',
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final cur in ['USD', 'NIO'])
              ChoiceChip(
                label: Text(cur == 'USD' ? 'USD' : 'C\$'),
                selected: currency == cur,
                onSelected: (_) => setState(() => currency = cur),
              ),
          ],
        ),
        ExpansionTile(
          title: const Text('Cuentas incluidas'),
          subtitle: Text(
            '${rows('accounts').where((a) => selected.contains('${a['id']}') && a['currency'] == currency).length} seleccionadas en $currency',
          ),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final a in rows('accounts'))
                  if (a['currency'] == currency)
                    FilterChip(
                      label: Text(
                        '${a['name']}${a['is_active'] == false ? ' · Inactiva' : ''}',
                      ),
                      selected: selected.contains('${a['id']}'),
                      onSelected: (v) => setState(() {
                        v
                            ? selected.add('${a['id']}')
                            : selected.remove('${a['id']}');
                      }),
                    ),
              ],
            ),
          ],
        ),
        if (!rows('accounts').any(
          (a) => selected.contains('${a['id']}') && a['currency'] == currency,
        ))
          notice(
            'Selecciona al menos una cuenta de esta moneda para evaluar tu dinero disponible.',
          ),
        if (unknown > 0)
          notice(
            'Estimación parcial: hay ${unknown} servicios u obligaciones sin importe. No se descuentan hasta que definas cuánto pagarás.',
          ),
        if (!forecast) ...[
          metric(
            unknown > 0
                ? 'Disponible parcial estimado'
                : 'Dinero realmente disponible',
            p.available,
            prominent: true,
          ),
          metric('Saldo registrado en cuentas seleccionadas', p.balance),
          metric('Apartado para metas', p.reserved),
          metric('Compromisos hasta ${planDateText(p.cutoff)}', p.commitments),
          notice(
            p.noIncome
                ? 'No hay un próximo ingreso registrado para esta selección dentro de un año. Se reservaron los compromisos de los próximos 30 días. Añade tu próximo ingreso en «Nueva previsión».'
                : 'Se reservan también los pagos del día del próximo ingreso, por prudencia. El ingreso sigue siendo una previsión.',
          ),
          if (p.reserved > p.balance)
            notice(
              'Has apartado para metas más dinero que el saldo de estas cuentas. Revisa las reservas para evitar asignar el mismo dinero dos veces.',
            ),
          if (balanceDisplayUnits(p.available) < 0)
            notice(
              'Con estos datos no alcanza para cubrir lo apartado y los compromisos. Revisa los pagos o las reservas.',
            ),
        ] else ...[
          metric(
            'Saldo previsto al finalizar los 30 días',
            p.daily.last,
            prominent: true,
          ),
          metric(
            'De ese saldo, libre de reservas para metas',
            planningSum(p.daily.last, -p.reserved),
          ),
          if (p.daily.any((v) => balanceDisplayUnits(v) < 0))
            notice(
              'La proyección cae por debajo de cero. Consulta las fechas y los movimientos previstos.',
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Evolución del saldo previsto'),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 210,
                    child: LineChart(
                      LineChartData(
                        minX: 0,
                        maxX: 30,
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipItems: (spots) => [
                              for (final spot in spots)
                                LineTooltipItem(
                                  '${planDateText(DateTime(today.year, today.month, today.day + spot.x.toInt()))}\n${formatBalanceMoneyCents(p.daily[spot.x.toInt().clamp(0, 30)], currency)}',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 10,
                              reservedSize: 30,
                              getTitlesWidget: (v, meta) => Text(
                                '${DateTime(today.year, today.month, today.day + v.toInt()).day}/${DateTime(today.year, today.month, today.day + v.toInt()).month}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (var i = 0; i < p.daily.length; i++)
                                FlSpot(i.toDouble(), p.daily[i] / moneyScale),
                            ],
                            color: primaryColor,
                            isCurved: false,
                            barWidth: 3,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              color: primaryColor.withAlpha(18),
                            ),
                          ),
                        ],
                      ),
                      duration: Duration.zero,
                    ),
                  ),
                  notice(
                    'Toca la línea para ver fecha e importe. Cada día suma los ingresos y salidas previstos; los pagos vencidos se ubican hoy.',
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Text(
          'Compromisos e ingresos considerados',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        notice(
          'Los pagos sin cuenta asignada se reservan en las cuentas seleccionadas de su moneda. Se incluyen cortes pendientes, cuotas, deudas sin cuotas activas y servicios. Los servicios vencidos se revisan hasta 30 días atrás. Las deudas sin fecha no se proyectan. En deudas sin cuotas solo se conoce el capital pendiente; los intereses no programados quedan fuera. No se convierten monedas.',
        ),
        if (known.isEmpty && unknown == 0)
          notice('No hay compromisos ni ingresos programados en este período.'),
        for (final e in shownEvents)
          Card(
            child: ListTile(
              title: Text('${e['title']}'),
              subtitle: Text(
                '${planDateText(planDate(e['due_date']))} · ${e['direction'] == 'income' ? 'Ingreso previsto' : 'Salida pendiente'}${planDate(e['due_date']).isBefore(today) ? ' · Vencido' : ''}',
              ),
              trailing: Text(
                e['amount'] == null
                    ? 'Por definir'
                    : '${e['direction'] == 'income' ? '+' : '−'}${formatMoneyCents(moneyCents(e['amount']), currency)}',
              ),
            ),
          ),
        const SizedBox(height: 16),
        ExpansionTile(
          title: const Text('Gestionar previsiones manuales'),
          subtitle: const Text('Activas y últimas 50 realizadas'),
          children: [
            notice(
              'Al marcar una previsión como realizada, comprueba que el movimiento real ya esté registrado. No se enlazan automáticamente. Evita repetir aquí los pagos que ya aparecen arriba.',
            ),
            for (final r in rows('plans'))
              ListTile(
                title: Text('${r['name']}'),
                subtitle: Text(
                  '${r['currency']} · ${planDateText(planDate(r['due_date']))} · ${r['completed'] == true
                      ? 'Realizada'
                      : r['direction'] == 'income'
                      ? 'Ingreso previsto'
                      : 'Salida prevista'}',
                ),
                trailing: menu(false, r),
              ),
          ],
        ),
      ],
    );
  }

  Widget goals() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
    children: [
      notice(
        'Se muestran las metas activas y las últimas 50 archivadas. Define una cantidad y una fecha. El dinero «ya apartado» se reserva para esta meta dentro de una cuenta; no es un ingreso ni una transferencia. No asignes el mismo dinero a varias metas.',
      ),
      if (rows('goals').isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(Icons.savings_outlined, size: 56),
              SizedBox(height: 12),
              Text('Tu próxima meta empieza aquí'),
              Text('Crea una meta y calcula cuánto separar cada mes.'),
            ],
          ),
        ),
      for (final g in rows('goals'))
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${g['name']}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    menu(true, g),
                  ],
                ),
                Text(
                  '${planDateText(planDate(g['deadline']))} · ${g['currency']}${g['archived'] == true ? ' · Archivada' : ''}',
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value:
                      (moneyCents(g['saved_amount']) /
                              moneyCents(g['target_amount']))
                          .clamp(0.0, 1.0),
                ),
                const SizedBox(height: 12),
                Text(
                  '${formatMoneyCents(moneyCents(g['saved_amount']), g['currency'])} de ${formatMoneyCents(moneyCents(g['target_amount']), g['currency'])}',
                ),
                if (g['archived'] != true) ...[
                  if (moneyCents(g['saved_amount']) >=
                      moneyCents(g['target_amount']))
                    const Text(
                      '¡Meta alcanzada! La reserva se conserva hasta que la archives o cambies el importe apartado.',
                    )
                  else ...[
                    Text(
                      '${planDate(g['deadline']).isBefore(planDate(snapshot!['today'])) ? 'Pendiente ahora' : 'Aporte mensual sugerido'}: ${formatMoneyCents(goalMonthlyUnits(g, planDate(snapshot!['today'])), g['currency'])}',
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    notice(
                      'Se reparte lo que falta entre este mes y el mes de la fecha objetivo, ambos incluidos. Es una sugerencia; no se programan cargos automáticamente.',
                    ),
                  ],
                ],
                if (g['account_id'] != null)
                  Text(
                    'Apartado en: ${rows('accounts').where((a) => a['id'] == g['account_id']).map((a) => a['name']).firstOrNull ?? 'Cuenta no disponible'}',
                  ),
              ],
            ),
          ),
        ),
    ],
  );
}
