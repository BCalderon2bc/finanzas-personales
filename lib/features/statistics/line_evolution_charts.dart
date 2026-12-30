import '../../core/design_tokens.dart';
import '../tools/tools_repository.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/app_theme.dart' show appMuted, primaryColor;
import '../../utils/money.dart';
import '../../widgets/date_period_field.dart';
import '../../widgets/app_motion.dart';
import 'line_evolution_logic.dart';
import 'line_evolution_repository.dart';
import 'line_evolution_detail.dart';

class StatisticsEvolutionCharts extends StatefulWidget {
  const StatisticsEvolutionCharts({super.key, required this.revision});
  final int revision;
  @override
  State<StatisticsEvolutionCharts> createState() =>
      _StatisticsEvolutionChartsState();
}

class _StatisticsEvolutionChartsState extends State<StatisticsEvolutionCharts> {
  Map<String, dynamic>? options;
  String? error;
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant StatisticsEvolutionCharts old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) load();
  }

  Future<void> load() async {
    final token = ++request;
    try {
      final result = await lineOptions();
      if (mounted && token == request)
        setState(() {
          options = result;
          error = null;
        });
    } catch (e) {
      if (mounted && token == request) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Evolución de tus movimientos',
        style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: AppSpace.sm),
      Text(
        'Cada gráfica tiene sus propios filtros. Solo registra actividad real; no son proyecciones ni saldos bancarios.',
        style: TextStyle(color: appMuted),
      ),
      const SizedBox(height: AppSpace.md),
      if (error != null)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(
              children: [
                Text('No se pudieron cargar los filtros: $error'),
                TextButton(onPressed: load, child: const Text('Reintentar')),
              ],
            ),
          ),
        )
      else if (options == null)
        const LinearProgressIndicator()
      else
        for (final source in ['accounts', 'cards', 'debts']) ...[
          LineEvolutionChart(
            source: source,
            options: [
              for (final r in options![source] as List)
                Map<String, dynamic>.from(r as Map),
            ],
            revision: widget.revision,
          ),
          const SizedBox(height: AppSpace.md),
        ],
    ],
  );
}

class LineEvolutionChart extends StatefulWidget {
  const LineEvolutionChart({
    super.key,
    required this.source,
    required this.options,
    required this.revision,
    this.fixedEntity,
    this.accountTransfers = false,
    this.initialCurrency = 'USD',
    this.initialPreset,
  });
  final Map<String, dynamic>? initialPreset;
  final String? fixedEntity;
  final bool accountTransfers;
  final String initialCurrency;
  final String source;
  final List<Map<String, dynamic>> options;
  final int revision;
  @override
  State<LineEvolutionChart> createState() => _LineEvolutionChartState();
}

class _LineEvolutionChartState extends State<LineEvolutionChart> {
  late DateTimeRange range;
  late String kind;
  String currency = 'USD', grouping = 'day';
  String? entity, error;
  bool cumulative = false, busy = true;
  int request = 0;
  Map<String, dynamic>? data;
  String get heading => switch (widget.source) {
    'accounts' =>
      widget.fixedEntity == null
          ? 'Cuentas y efectivo'
          : 'Entradas y salidas de esta cuenta',
    'cards' => 'Tarjetas de crédito',
    _ => 'Deudas y préstamos',
  };
  Map<String, String> get kinds => switch (widget.source) {
    'accounts' =>
      widget.accountTransfers
          ? {
              'all_income': 'Todas las entradas',
              'all_expense': 'Todas las salidas',
              'income': 'Entradas sin transferencias',
              'expense': 'Salidas sin transferencias',
            }
          : {
              'expense': 'Salidas sin transferencias',
              'income': 'Entradas sin transferencias',
            },
    'cards' => {'expense': 'Gasto neto', 'payment': 'Pagos'},
    _ => {'payment': 'Pagos realizados', 'new_debt': 'Deudas registradas'},
  };
  LineQuery get query => LineQuery(
    source: widget.source,
    kind: kind,
    start: range.start,
    end: range.end,
    currency: currency,
    entity: entity,
  );
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    range = DateTimeRange(
      start: DateTime(now.year, now.month),
      end: DateTime(now.year, now.month + 1, 0),
    );
    kind = kinds.keys.first;
    entity = widget.fixedEntity;
    currency = ['USD', 'NIO'].contains(widget.initialCurrency)
        ? widget.initialCurrency
        : 'USD';
    final preset = widget.initialPreset;
    if (preset != null) {
      if (kinds.containsKey(preset['kind'])) kind = '${preset['kind']}';
      if (['USD', 'NIO'].contains(preset['currency']))
        currency = '${preset['currency']}';
      if (['day', 'week', 'month'].contains(preset['grouping']))
        grouping = '${preset['grouping']}';
      cumulative = preset['cumulative'] == true;
      final id = preset['entity'];
      if (id != null && widget.options.any((r) => r['id'] == id))
        entity = '$id';
      final start = DateTime.tryParse('${preset['start']}'),
          end = DateTime.tryParse('${preset['end']}');
      if (start != null &&
          end != null &&
          !end.isBefore(start) &&
          end.difference(start).inDays <= 366)
        range = DateTimeRange(start: start, end: end);
    }
    load();
  }

  Future<void> saveFavorite() async {
    final controller = TextEditingController(text: heading);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Guardar reporte favorito'),
        content: TextField(
          controller: controller,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Nombre del reporte'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await saveTool('favorite', {
        'name': name,
        'source': widget.source,
        'kind': kind,
        'currency': currency,
        'grouping': grouping,
        'cumulative': cumulative,
        'entity': entity,
        'start': toolDay(range.start),
        'end': toolDay(range.end),
      });
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Guardado en Herramientas > Reportes favoritos.'),
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  @override
  void didUpdateWidget(covariant LineEvolutionChart old) {
    super.didUpdateWidget(old);
    if (old.fixedEntity != widget.fixedEntity) {
      entity = widget.fixedEntity;
      currency = ['USD', 'NIO'].contains(widget.initialCurrency)
          ? widget.initialCurrency
          : 'USD';
      load();
      return;
    }
    final missing =
        widget.fixedEntity == null &&
        entity != null &&
        !widget.options.any((r) => r['id'] == entity);
    if (missing) entity = null;
    if (missing || old.revision != widget.revision) load();
  }

  @override
  void dispose() {
    request++;
    super.dispose();
  }

  Future<void> load() async {
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      data = null;
    });
    try {
      evolutionPoints([], range.start, range.end, 'day', false);
      final result = await loadLineData(query);
      // Verifica la precisión antes de dibujar o presentar importes.
      moneyCents(result['total']);
      evolutionPoints(
        [
          for (final r in result['days'] as List)
            Map<String, dynamic>.from(r as Map),
        ],
        range.start,
        range.end,
        grouping,
        cumulative,
      );
      if (mounted && token == request)
        setState(() {
          data = result;
          busy = false;
        });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> details(EvolutionPoint point) async {
    await showAppMotionDialog<void>(
      context: context,
      builder: (_) => LineEvolutionDetail(
        query: LineQuery(
          source: widget.source,
          kind: kind,
          start: cumulative ? range.start : point.start,
          end: point.end,
          currency: currency,
          entity: entity,
        ),
        expected: point.units,
        title: '${kinds[kind]}${cumulative ? ' · Acumulado' : ''}',
      ),
    );
  }

  Widget optionLabel(String label) {
    final at = label.lastIndexOf(' · ••');
    if (at < 0)
      return Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return Row(
      children: [
        Expanded(
          child: Text(
            label.substring(0, at),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Text(label.substring(at + 3), softWrap: false),
      ],
    );
  }

  Widget field(
    String label,
    String value,
    Map<String, String> choices,
    ValueChanged<String> changed,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label:$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final entry in choices.entries)
        DropdownMenuItem(value: entry.key, child: optionLabel(entry.value)),
    ],
    onChanged: (v) {
      if (v != null) changed(v);
    },
  );
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  heading,
                  style: const TextStyle(
                    fontSize: AppType.section,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: busy ? null : saveFavorite,
                icon: const Icon(Icons.bookmark_add_outlined),
                tooltip: 'Guardar filtros como reporte favorito',
              ),
              IconButton(
                onPressed: busy ? null : load,
                icon: const Icon(Icons.refresh),
                tooltip: 'Actualizar esta gráfica',
              ),
            ],
          ),
          if (widget.initialPreset?['entity'] != null &&
              !widget.options.any(
                (r) => r['id'] == widget.initialPreset?['entity'],
              ))
            const Padding(
              padding: EdgeInsets.only(top: AppSpace.sm),
              child: Text(
                'La selección guardada ya no existe. Se muestran todas las entidades; revisa el selector.',
              ),
            ),
          if (widget.fixedEntity != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.micro),
              child: Text(
                '${widget.options.where((r) => r['id'] == widget.fixedEntity).map((r) => r['label']).firstOrNull ?? 'Cuenta seleccionada'}',
                style: TextStyle(color: appMuted),
              ),
            ),
          const SizedBox(height: AppSpace.md),
          LayoutBuilder(
            builder: (context, box) {
              final narrow =
                  box.maxWidth <
                  650 * MediaQuery.textScalerOf(context).scale(14) / 14;
              final controls = [
                field('Mostrar', kind, kinds, (v) {
                  setState(() => kind = v);
                  load();
                }),
                if (widget.fixedEntity == null)
                  field(
                    widget.source == 'accounts'
                        ? 'Cuenta'
                        : widget.source == 'cards'
                        ? 'Tarjeta'
                        : 'Deuda',
                    entity ?? 'all',
                    {
                      'all': widget.source == 'accounts'
                          ? 'Todas las cuentas'
                          : widget.source == 'cards'
                          ? 'Todas las tarjetas'
                          : 'Todas las deudas',
                      for (final r in widget.options)
                        '${r['id']}': '${r['label']}',
                    },
                    (v) {
                      setState(() => entity = v == 'all' ? null : v);
                      load();
                    },
                  ),
                field('Agrupar', grouping, {
                  'day': 'Por día',
                  'week': 'Por semana',
                  'month': 'Por mes',
                }, (v) => setState(() => grouping = v)),
              ];
              return Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.md,
                children: [
                  for (var i = 0; i < controls.length; i++)
                    SizedBox(
                      width: narrow
                          ? box.maxWidth
                          : i == 1 && widget.fixedEntity == null
                          ? math.min(350, box.maxWidth)
                          : 190,
                      child: controls[i],
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.micro,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final cur in ['USD', 'NIO'])
                ChoiceChip(
                  label: Text(cur == 'USD' ? 'USD' : 'C\$', softWrap: false),
                  selected: currency == cur,
                  onSelected: (_) {
                    setState(() => currency = cur);
                    load();
                  },
                ),
              FilterChip(
                label: const Text('Acumulado del período'),
                selected: cumulative,
                onSelected: (v) => setState(() => cumulative = v),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          DatePeriodField(
            start: range.start,
            end: range.end,
            onChanged: (v) {
              setState(() => range = v);
              load();
            },
          ),
          const SizedBox(height: AppSpace.md),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(AppSpace.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null)
            Column(
              children: [
                Text('No se pudo cargar la gráfica: $error'),
                TextButton(onPressed: load, child: const Text('Reintentar')),
              ],
            )
          else if (data != null)
            plot(context),
          const SizedBox(height: AppSpace.md),
          Text(switch (widget.source) {
            'accounts' =>
              kind == 'all_income' || kind == 'all_expense'
                  ? 'Todas las entradas incluyen ingresos, depósitos, cobros y transferencias recibidas. Todas las salidas incluyen gastos, retiros, pagos y transferencias enviadas. Las transferencias usan el importe debitado o recibido en esta cuenta. El saldo inicial no se cuenta como entrada. Los totales corresponden al período seleccionado; los cobros pueden desglosarse en capital e intereses.'
                  : 'Flujo de cuentas y efectivo: incluye depósitos, cobros, retiros, abonos de préstamos y pagos de tarjetas. Excluye transferencias entre tus propias cuentas. No equivale al resultado financiero de ingresos menos gastos. Los cobros pueden aparecer desglosados en capital e intereses.',
            'cards' =>
              kind == 'expense'
                  ? 'Compras, intereses, seguros y comisiones menos devoluciones. Un retiro de efectivo aporta solo su comisión; no incluye pagos ni capital prestado a terceros.'
                  : 'Pagos vigentes en la moneda de la tarjeta, aunque el débito bancario haya sido en otra moneda.',
            _ =>
              kind == 'payment'
                  ? 'Abonos vigentes: capital + intereses + seguro y otros cargos, contando el seguro una sola vez. Incluye deudas activas y ya pagadas; excluye abonos anulados.'
                  : 'Capital original por fecha de inicio (si falta, fecha de creación). Usa los valores actuales y excluye deudas canceladas. No representa el saldo pendiente.',
          }, style: TextStyle(color: appMuted, fontSize: AppType.caption, height: 1.4)),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Convierte cada movimiento con su tasa propia; si no tiene una válida, usa la tasa de la app. El detalle conserva la moneda original.',
            style: TextStyle(
              color: appMuted,
              fontSize: AppType.caption,
              height: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
  Widget plot(BuildContext context) {
    late final List<EvolutionPoint> points;
    try {
      points = evolutionPoints(
        [
          for (final r in data!['days'] as List)
            Map<String, dynamic>.from(r as Map),
        ],
        range.start,
        range.end,
        grouping,
        cumulative,
      );
    } catch (e) {
      return Text('No se pudo presentar la gráfica: $e');
    }
    final total = moneyCents(data!['total']);
    final count = (data!['count'] as num).toInt();
    final skipped = (data!['skipped'] as num).toInt();
    final color = kind == 'income' || kind == 'all_income' || kind == 'payment'
        ? const Color(0xFF397455)
        : primaryColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.sm,
          children: [
            Text(
              'Total: ${formatMoneyCents(total, currency)}',
              style: TextStyle(
                fontSize: AppType.title,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            Text('$count movimientos'),
          ],
        ),
        if (skipped > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Text(
              '$skipped movimientos sin tasa válida quedaron fuera de la gráfica y del detalle. Configura la tasa de la app para incluirlos.',
            ),
          ),
        const SizedBox(height: AppSpace.md),
        if (count == 0)
          const Padding(
            padding: EdgeInsets.all(AppSpace.lg),
            child: Text('Sin movimientos para estos filtros.'),
          )
        else
          SizedBox(
            height: 250,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: math.max(1, points.length - 1).toDouble(),
                gridData: const FlGridData(show: true),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: math
                          .max(1, (points.length - 1) / 3)
                          .ceilToDouble(),
                      getTitlesWidget: (v, meta) {
                        final i = v.round();
                        if (i < 0 || i >= points.length)
                          return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: AppSpace.sm),
                          child: Text(
                            evolutionDay(points[i].start),
                            style: const TextStyle(fontSize: AppType.caption),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          '${evolutionDay(points[spot.spotIndex].start)}${points[spot.spotIndex].end == points[spot.spotIndex].start ? '' : '–${evolutionDay(points[spot.spotIndex].end)}'}\n${formatMoneyCents(points[spot.spotIndex].units, currency)}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent &&
                        response?.lineBarSpots?.isNotEmpty == true) {
                      final index = response!.lineBarSpots!.first.spotIndex;
                      if (index >= 0 && index < points.length)
                        details(points[index]);
                    }
                  },
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < points.length; i++)
                        FlSpot(i.toDouble(), points[i].units / moneyScale),
                    ],
                    color: color,
                    isCurved: false,
                    barWidth: 3,
                    dotData: FlDotData(show: points.length == 1),
                    belowBarData: BarAreaData(
                      show: true,
                      color: color.withAlpha(18),
                    ),
                  ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
        const SizedBox(height: AppSpace.sm),
        Text(
          cumulative
              ? 'Toca la línea para ver los movimientos acumulados desde el inicio hasta ese punto.'
              : 'Toca la línea para ver los movimientos de ese día, semana o mes.',
          style: TextStyle(color: appMuted, fontSize: AppType.caption),
        ),
        if (count > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showAppMotionDialog<void>(
                context: context,
                builder: (_) => LineEvolutionDetail(
                  query: query,
                  expected: total,
                  title: kinds[kind]!,
                ),
              ),
              icon: const Icon(Icons.list_alt_outlined),
              label: const Text('Ver movimientos del período'),
            ),
          ),
      ],
    );
  }
}
