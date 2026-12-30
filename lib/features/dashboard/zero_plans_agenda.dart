import '../../core/design_tokens.dart';
import '../../core/status_colors.dart';
import '../../widgets/adaptive_layout.dart';
import 'package:flutter/material.dart';
import '../../data/payment_agenda_labels.dart';
import '../../data/zero_plan_repository.dart';
import '../../utils/money.dart';
import '../credit_cards/zero_plans_page.dart';

class ZeroPlansAgenda extends StatefulWidget {
  const ZeroPlansAgenda({
    super.key,
    required this.refreshToken,
    required this.onChanged,
  });
  final Object refreshToken;
  final VoidCallback onChanged;
  @override
  State<ZeroPlansAgenda> createState() => _ZeroPlansAgendaState();
}

class _ZeroPlansAgendaState extends State<ZeroPlansAgenda> {
  ZeroPlanData? data;
  List<Map<String, dynamic>> cards = [], statements = [];
  String? error;
  bool loading = true, expanded = false;
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant ZeroPlansAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) load();
  }

  Future<void> load() async {
    final req = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final uid = zeroUser();
      final value = await loadZeroAgenda(uid);
      zeroSession(uid);
      if (!mounted || req != request) return;
      setState(() {
        data = value.data;
        cards = value.cards;
        statements = [];
        loading = false;
      });
    } catch (e) {
      if (mounted && req == request)
        setState(() {
          loading = false;
          error = '$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading)
      return const Padding(
        padding: EdgeInsets.only(top: AppSpace.md),
        child: LinearProgressIndicator(),
      );
    if (error != null)
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('No se pudieron cargar las cuotas tasa cero'),
        subtitle: Text(error!),
        trailing: IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
      );
    final plans = {
      for (final p in data!.plans.where((p) => p['is_voided'] != true))
        '${p['id']}': p,
    };
    final rows = data!.agendaInstallments(statements, today: DateTime.now());
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        const Text(
          'Cuotas tasa cero por revisar',
          style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700),
        ),
        const Text(
          'Cuotas pendientes, vencidas o de los próximos 7 días, sin corte vinculado válido. Un corte archivado conserva sus cuotas vinculadas. Si ya pagaste, revisa la asignación del pago antes de registrarlo otra vez.',
          style: TextStyle(fontSize: AppType.caption),
        ),
        AdaptiveColumns(
          minColumnWidth: 380,
          maxColumns: 3,
          spacing: AppSpace.md,
          children: rows.take(expanded ? rows.length : 4).map((i) {
            final p = plans['${i['plan_id']}']!,
                card = cards
                    .where((c) => c['id'] == p['credit_card_id'])
                    .firstOrNull;
            final stateColor = appDueColor(
              DateTime.tryParse('${i['due_date']}'),
            );
            return Card(
              color: stateColor.withValues(alpha: .06),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: stateColor.withValues(alpha: .3)),
              ),
              child: ListTile(
                leading: const Icon(Icons.calendar_month_outlined),
                title: Text(
                  '${p['description']} · cuota ${i['number']}/${p['total_installments']}',
                ),
                subtitle: Text(
                  '${agendaCardLabel(card, includeName: false)} · ${zeroDateLabel(i['due_date'])}\nPendiente: ${formatMoneyCents(data!.remaining(i), '${p['currency']}')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: card == null
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ZeroPlansPage(card: card),
                          ),
                        );
                        if (mounted) widget.onChanged();
                      },
              ),
            );
          }).toList(),
        ),
        if (rows.length > 4)
          TextButton(
            onPressed: () => setState(() => expanded = !expanded),
            child: Text(
              expanded
                  ? 'Mostrar menos'
                  : 'Ver todas las cuotas (${rows.length})',
            ),
          ),
      ],
    );
  }
}
