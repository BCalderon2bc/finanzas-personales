import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/payment_agenda_labels.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../utils/money.dart';
import '../../widgets/responsive_app_bar.dart';
import '../statistics/insights/insight_repository.dart';
import '../statistics/insights/insight_logic.dart';
import 'card_cost_repository.dart';
import '../planning/planning_logic.dart' show planningSum;

const _costKinds = {
  'interest': 'Intereses',
  'insurance': 'Seguros',
  'membership': 'Membresías y anualidades',
  'fees': 'Otras comisiones',
};

class CardCostsPage extends StatefulWidget {
  const CardCostsPage({super.key, this.initialCardId});
  final String? initialCardId;
  @override
  State<CardCostsPage> createState() => _CardCostsPageState();
}

class _CardCostsPageState extends State<CardCostsPage> {
  final repository = InsightRepository();
  List<InsightRow> cards = [];
  InsightRow? data;
  late DateTime month;
  String? cardId;
  bool annual = false, busy = true;
  String? error;
  int revision = 0, request = 0;
  @override
  void initState() {
    super.initState();
    month = DateTime(DateTime.now().year, DateTime.now().month);
    cardId = widget.initialCardId;
    load();
  }

  @override
  void dispose() {
    request++;
    repository.dispose();
    super.dispose();
  }

  Future<void> load({bool refresh = false}) async {
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      data = null;
    });
    try {
      final uid = productivityUser();
      if (refresh || cards.isEmpty) {
        final raw = await supabase
            .from('credit_cards')
            .select('id,card_reference,financial_institutions(name)')
            .eq('user_id', uid)
            .order('id')
            .limit(501);
        checkProductivityUser(uid);
        if (!mounted || token != request) return;
        if (raw.length > 500) throw StateError('Demasiadas tarjetas.');
        cards = insightRows(raw)..sort((a, b) => label(a).compareTo(label(b)));
        if (!cards.any((c) => c['id'] == cardId)) cardId = null;
      }
      if (refresh) {
        revision++;
        repository.clear();
      }
      final result = await repository.load(
        annual ? 'annual_cards' : 'monthly_cards',
        month,
        'USD',
        revision,
      );
      checkProductivityUser(uid);
      if (mounted && token == request)
        setState(() {
          data = result;
          busy = false;
        });
    } catch (_) {
      if (mounted && token == request)
        setState(() {
          busy = false;
          error =
              'No se pudieron consultar los costos. Revisa que las funciones estén instaladas e intenta de nuevo.';
        });
    }
  }

  String label(InsightRow c) => agendaCardLabel(c, includeName: false);
  String labelId(String id) =>
      label(cards.firstWhere((c) => '${c['id']}' == id, orElse: () => {}));
  List<InsightRow> get rows => insightRows(
    data?['rows'],
  ).where((r) => cardId == null || '${r['id']}' == cardId).toList();
  int sum(List<InsightRow> items, String cur, String key, [String? kind]) =>
      items
          .where(
            (r) => r['currency'] == cur && (kind == null || r['kind'] == kind),
          )
          .fold(0, (s, r) => planningSum(s, moneyCents(r[key])));
  String money(int value, String cur) => formatMoneyCents(value, cur);
  void periodChanged(DateTime value) {
    month = value;
    load();
  }

  void help() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Cómo consultar los costos'),
      content: const SingleChildScrollView(
        child: Text(
          '1. Elige una tarjeta o Todas las tarjetas.\n\n2. Selecciona Mes o Año y el período.\n\n3. Consulta los totales separados en dólares y córdobas y su comparación con el período anterior.\n\n4. Toca un total o un tipo de cargo para ver los movimientos, del más reciente al más antiguo.\n\nLos cargos incluyen intereses, seguros, membresías clasificadas y comisiones. No incluyen compras ni pagos. Los bonificables pendientes se consultan aparte en el detalle de la tarjeta.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
  void detail({String? id, String kind = 'all', String currency = 'all'}) {
    if (data == null || busy) return;
    final from = annual ? DateTime(month.year) : month;
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _CostMovementsPage(
          cardId: id ?? cardId,
          kind: kind,
          currency: currency,
          cards: List.of(cards),
          from: cardCostDay(from),
          through: '${data!['through']}',
        ),
      ),
    );
  }

  Widget totalCard(String cur) {
    final current = sum(rows, cur, 'current'),
        previous = sum(rows, cur, 'previous');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              cur == 'USD' ? 'Dólares · USD' : 'Córdobas · NIO',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpace.sm),
            const Text('Total de intereses y cargos'),
            Text(
              money(current, cur),
              style: TextStyle(
                fontSize: AppType.heading,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            Text(
              'Anterior: ${money(previous, cur)} · Diferencia: ${money(current - previous, cur)}',
            ),
            const Divider(height: 24),
            for (final k in _costKinds.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(k.value),
                subtitle: Text(
                  money(sum(rows, cur, 'current', k.key), cur),
                  style: const TextStyle(
                    fontSize: AppType.section,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => detail(kind: k.key, currency: cur),
              ),
            OutlinedButton.icon(
              onPressed: () => detail(currency: cur),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Ver movimientos'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final maxMonth = month.year == today.year ? today.month : 12;
    return Scaffold(
      appBar: responsiveAppBar(
        context,
        title: const Text('Intereses y cargos'),
        actions: [
          IconButton(
            onPressed: help,
            tooltip: 'Cómo funciona',
            icon: const Icon(Icons.help_outline),
          ),
          IconButton(
            onPressed: busy ? null : () => load(refresh: true),
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey('card-$cardId-${cards.length}'),
                        initialValue: cards.any((c) => c['id'] == cardId)
                            ? cardId
                            : 'all',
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
                                label(c),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: busy
                            ? null
                            : (v) => setState(
                                () => cardId = v == 'all' ? null : v,
                              ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Wrap(
                        spacing: AppSpace.md,
                        runSpacing: AppSpace.md,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: false, label: Text('Mes')),
                              ButtonSegment(value: true, label: Text('Año')),
                            ],
                            selected: {annual},
                            onSelectionChanged: busy
                                ? null
                                : (s) {
                                    annual = s.first;
                                    load();
                                  },
                          ),
                          SizedBox(
                            width: 140,
                            child: DropdownButtonFormField<int>(
                              key: ValueKey('year-${month.year}'),
                              initialValue: month.year,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Año',
                              ),
                              items: [
                                for (int y = today.year; y >= 2000; y--)
                                  DropdownMenuItem(value: y, child: Text('$y')),
                              ],
                              onChanged: busy
                                  ? null
                                  : (v) {
                                      if (v != null)
                                        periodChanged(
                                          DateTime(
                                            v,
                                            v == today.year &&
                                                    month.month > today.month
                                                ? today.month
                                                : month.month,
                                          ),
                                        );
                                    },
                            ),
                          ),
                          if (!annual)
                            SizedBox(
                              width: 190,
                              child: DropdownButtonFormField<int>(
                                key: ValueKey(
                                  'month-${month.year}-${month.month}',
                                ),
                                initialValue: month.month,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Mes',
                                ),
                                items: [
                                  for (int m = 1; m <= maxMonth; m++)
                                    DropdownMenuItem(
                                      value: m,
                                      child: Text(
                                        insightMonthLabel(
                                          DateTime(month.year, m),
                                        ).replaceAll(' ${month.year}', ''),
                                      ),
                                    ),
                                ],
                                onChanged: busy
                                    ? null
                                    : (v) {
                                        if (v != null)
                                          periodChanged(
                                            DateTime(month.year, v),
                                          );
                                      },
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Text(
                  'Cargos registrados, separados por moneda. No incluye compras ni pagos de tarjeta.',
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null) ...[
                Text(error!),
                TextButton(onPressed: load, child: const Text('Reintentar')),
              ],
              if (data != null) ...[
                Text(
                  'Hasta ${data!['through']} · anterior hasta ${data!['prior_through']}. ${annual ? 'Comparación anual.' : 'Mes actual: mismos días; meses cerrados: meses completos.'}',
                ),
                LayoutBuilder(
                  builder: (context, box) => box.maxWidth >= 700
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: totalCard('USD')),
                            Expanded(child: totalCard('NIO')),
                          ],
                        )
                      : Column(children: [totalCard('USD'), totalCard('NIO')]),
                ),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpace.md),
                    child: Text(
                      'No hay cargos registrados en estos períodos para la selección.',
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.only(
                    top: AppSpace.lg,
                    bottom: AppSpace.sm,
                  ),
                  child: Text(
                    'Detalle por tarjeta',
                    style: TextStyle(
                      fontSize: AppType.section,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final c in cards.where(
                  (c) => cardId == null || c['id'] == cardId,
                ))
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            label(c),
                            style: const TextStyle(
                              fontSize: AppType.body,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          for (final cur in ['USD', 'NIO'])
                            Text(
                              '$cur · ${money(sum(rows.where((r) => r['id'] == c['id']).toList(), cur, 'current'), cur)}',
                              style: const TextStyle(fontSize: AppType.section),
                            ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => detail(id: '${c['id']}'),
                              icon: const Icon(Icons.receipt_long_outlined),
                              label: const Text('Ver cargos de esta tarjeta'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CostMovementsPage extends StatefulWidget {
  const _CostMovementsPage({
    required this.cardId,
    required this.kind,
    required this.currency,
    required this.cards,
    required this.from,
    required this.through,
  });
  final String? cardId;
  final String kind, currency, from, through;
  final List<InsightRow> cards;
  @override
  State<_CostMovementsPage> createState() => _CostMovementsPageState();
}

class _CostMovementsPageState extends State<_CostMovementsPage> {
  final rows = <InsightRow>[];
  List<InsightRow> totals = [];
  bool busy = false, more = false, failed = false;
  InsightRow? cursor;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final uid = productivityUser();
      final result = Map<String, dynamic>.from(
        await supabase.rpc(
              'app_card_period_cost_detail_v1',
              params: {
                'p_from': widget.from,
                'p_through': widget.through,
                'p_card': widget.cardId,
                'p_kind': widget.kind,
                'p_currency': widget.currency,
                'p_offset': DateTime.now().timeZoneOffset.inMinutes,
                'p_cursor': cursor,
              },
            )
            as Map,
      );
      checkProductivityUser(uid);
      if (!mounted) return;
      setState(() {
        rows.addAll(insightRows(result['rows']));
        totals = insightRows(result['totals']);
        more = result['has_more'] == true;
        busy = false;
        if (rows.isNotEmpty)
          cursor = {'date': rows.last['date'], 'id': rows.last['id']};
      });
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          failed = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: responsiveAppBar(
      context,
      title: Text(
        widget.kind == 'all' ? 'Detalle de cargos' : _costKinds[widget.kind]!,
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.md),
          children: [
            Text('${widget.from} – ${widget.through} · más recientes primero'),
            for (final t in totals)
              Text(
                '${t['currency']}: ${formatMoneyCents(moneyCents(t['amount']), '${t['currency']}')} · ${t['count']} cargos',
                style: const TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (busy) const LinearProgressIndicator(),
            if (failed)
              TextButton(
                onPressed: load,
                child: const Text('No se pudo cargar el detalle. Reintentar'),
              ),
            if (!busy && !failed && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpace.lg),
                child: Text('No hay cargos para este filtro.'),
              ),
            for (final r in rows)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r['description']}',
                        style: const TextStyle(
                          fontSize: AppType.section,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        agendaCardLabel(
                          widget.cards.firstWhere(
                            (c) => c['id'] == r['card_id'],
                            orElse: () => {},
                          ),
                          includeName: false,
                        ),
                      ),
                      Text(
                        '${cardCostDay(DateTime.parse('${r['date']}').toLocal())} · ${_costKinds[r['kind']] ?? r['kind']}',
                      ),
                      Text(
                        formatMoneyCents(
                          moneyCents(r['amount']),
                          '${r['currency']}',
                        ),
                        style: const TextStyle(
                          fontSize: AppType.title,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if ('${r['reference'] ?? ''}'.isNotEmpty)
                        Text('Referencia: ${r['reference']}'),
                    ],
                  ),
                ),
              ),
            if (more)
              OutlinedButton(
                onPressed: busy ? null : load,
                child: const Text('Cargar 25 más'),
              ),
          ],
        ),
      ),
    ),
  );
}
