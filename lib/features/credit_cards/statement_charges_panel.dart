import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/card_statement_logic.dart' show shortStatementDate;
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../utils/money.dart';
import '../person_accounts/person_receipts_dialog.dart';
import 'statement_charge_period.dart';

const _kinds = {
  'all': 'Todos los cobros',
  'interest': 'Intereses',
  'insurance': 'Seguros',
  'membership': 'Membresías y anualidades',
  'fees': 'Otras comisiones',
};

class StatementChargesPanel extends StatefulWidget {
  const StatementChargesPanel({
    super.key,
    required this.statement,
    required this.statements,
    this.initiallyExpanded = false,
  });
  final Map<String, dynamic> statement;
  final List<Map<String, dynamic>> statements;
  final bool initiallyExpanded;
  @override
  State<StatementChargesPanel> createState() => _StatementChargesPanelState();
}

class _StatementChargesPanelState extends State<StatementChargesPanel> {
  StatementChargePeriod? period;
  final rows = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> totals = [];
  bool busy = false, loaded = false, hasMore = false, custom = false;
  String kind = 'all';
  String? error;
  int request = 0;
  @override
  void initState() {
    super.initState();
    period = statementChargePeriod(widget.statement, widget.statements);
    if (widget.initiallyExpanded && period != null) load();
  }

  @override
  void dispose() {
    request++;
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    if (busy || period == null) return;
    final token = ++request;
    final cursor = more && rows.isNotEmpty
        ? {'date': rows.last['date'], 'id': rows.last['id']}
        : null;
    setState(() {
      busy = true;
      error = null;
      if (!more) {
        rows.clear();
        totals = [];
        hasMore = false;
      }
    });
    String day(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    try {
      final uid = productivityUser();
      final raw = Map<String, dynamic>.from(
        await supabase.rpc(
              'app_card_period_cost_detail_v1',
              params: {
                'p_from': day(period!.from),
                'p_through': day(period!.through),
                'p_card': widget.statement['credit_card_id'],
                'p_currency': widget.statement['currency'],
                'p_kind': kind,
                'p_offset': DateTime.now().timeZoneOffset.inMinutes,
                'p_cursor': cursor,
              },
            )
            as Map,
      );
      checkProductivityUser(uid);
      if (!mounted || token != request) return;
      final next = [
        for (final r in raw['rows'] as List)
          Map<String, dynamic>.from(r as Map),
      ];
      setState(() {
        final seen = rows.map((r) => r['id']).toSet();
        rows.addAll(next.where((r) => seen.add(r['id'])));
        totals = [
          for (final r in raw['totals'] as List)
            Map<String, dynamic>.from(r as Map),
        ];
        hasMore = raw['has_more'] == true;
        loaded = true;
        busy = false;
      });
    } catch (_) {
      if (mounted && token == request)
        setState(() {
          busy = false;
          error =
              'No se pudieron consultar los cobros. Reintenta y verifica que esté instalada la función app_card_period_cost_detail_v1 de Intereses y cargos.';
        });
    }
  }

  Future<void> chooseRange() async {
    if (busy || period == null) return;
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: period!.from,
        end: period!.through,
      ),
      helpText: 'Período del estado de cuenta',
    );
    if (selected == null || !mounted) return;
    if (selected.end.difference(selected.start).inDays > 365) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona un período de hasta un año.')),
      );
      return;
    }
    setState(() {
      period = StatementChargePeriod(
        selected.start,
        selected.end,
        estimated: false,
      );
      custom = true;
    });
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final currency = '${widget.statement['currency']}';
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: AppSpace.md),
      initiallyExpanded: widget.initiallyExpanded,
      maintainState: true,
      title: const Text('Intereses y cargos cobrados'),
      subtitle: const Text('Ver movimientos, conceptos y total'),
      onExpansionChanged: (open) {
        if (open && !loaded && !busy && period != null) load();
      },
      children: [
        if (period == null)
          const Text(
            'No se puede determinar el período: revisa la fecha de corte.',
          )
        else ...[
          Text(
            '${shortStatementDate(period!.from.toIso8601String())} – ${shortStatementDate(period!.through.toIso8601String())}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            custom
                ? 'Período ajustado solo para esta consulta.'
                : period!.estimated
                ? 'Período estimado: falta el corte anterior en esta moneda. Ajusta las fechas según el documento del banco.'
                : 'Desde el día siguiente al corte anterior hasta este corte, inclusive.',
          ),
          const SizedBox(height: AppSpace.sm),
          const Text(
            'Los cobros se seleccionan por su fecha registrada; verifica el período con el banco. No se suman otra vez al saldo ni indican qué parte de los pagos se destinó a intereses. Los bonificables pendientes del documento se muestran aparte.',
          ),
          const SizedBox(height: AppSpace.md),
          DropdownButtonFormField<String>(
            initialValue: kind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Tipo de cobro'),
            items: [
              for (final entry in _kinds.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: busy
                ? null
                : (v) {
                    if (v == null) return;
                    kind = v;
                    load();
                  },
          ),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              TextButton.icon(
                onPressed: busy ? null : chooseRange,
                icon: const Icon(Icons.date_range),
                label: const Text('Ajustar período'),
              ),
              TextButton.icon(
                onPressed: busy ? null : () => load(),
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar cobros'),
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (loaded && (!busy || rows.isNotEmpty) && error == null) ...[
            for (final total in totals)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${_kinds[kind]} · ${total['count']} movimientos'),
                subtitle: Text('Total de todo el período filtrado · $currency'),
                trailing: null,
              ),
            Text(
              formatMoneyCents(
                totals.isEmpty ? 0 : moneyCents(totals.single['amount']),
                currency,
              ),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Text(
                  'No hay cobros registrados para este período y tipo. Revisa las fechas o el documento del banco.',
                ),
              ),
          ],
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${row['description']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${_kinds[row['kind']] ?? 'Cargo'} · ${shortStatementDate(row['date'])}',
                  ),
                  Text(
                    formatMoneyCents(moneyCents(row['amount']), currency),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if ('${row['reference'] ?? ''}'.trim().isNotEmpty)
                    Text('Referencia: ${row['reference']}'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: MovementReceiptsButton(
                      table: 'credit_card_transactions',
                      record: {'id': row['id'], 'is_voided': false},
                    ),
                  ),
                  const Divider(),
                ],
              ),
            ),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(AppSpace.md),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (hasMore && !busy)
            OutlinedButton(
              onPressed: () => load(more: true),
              child: const Text('Ver 25 cobros más'),
            ),
        ],
      ],
    );
  }
}
