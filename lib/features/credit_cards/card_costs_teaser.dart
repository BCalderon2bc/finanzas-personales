import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../planning/planning_logic.dart' show planningSum;
import '../statistics/insights/insight_logic.dart';
import '../statistics/insights/insight_repository.dart';
import 'card_costs_page.dart';

class CardCostsTeaser extends StatefulWidget {
  const CardCostsTeaser({
    super.key,
    required this.cardId,
    required this.repository,
    required this.revision,
    required this.onRefresh,
  });
  final String cardId;
  final InsightRepository repository;
  final Object revision;
  final Future<void> Function() onRefresh;
  @override
  State<CardCostsTeaser> createState() => _CardCostsTeaserState();
}

class _CardCostsTeaserState extends State<CardCostsTeaser> {
  late Future<InsightRow> future;
  @override
  void initState() {
    super.initState();
    fetch();
  }

  @override
  void didUpdateWidget(covariant CardCostsTeaser old) {
    super.didUpdateWidget(old);
    if (old.cardId != widget.cardId ||
        old.repository != widget.repository ||
        old.revision != widget.revision)
      fetch();
  }

  void fetch() {
    future = widget.repository.load(
      'monthly_cards',
      insightMonth(DateTime.now()),
      'USD',
      widget.revision,
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Intereses y cargos · este mes',
            style: TextStyle(
              fontSize: AppType.section,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          FutureBuilder<InsightRow>(
            future: future,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done)
                return const LinearProgressIndicator();
              if (s.hasError)
                return const Text(
                  'No se pudo consultar. Abre el detalle o actualiza la tarjeta.',
                );
              final rows = insightRows(
                s.data?['rows'],
              ).where((r) => '${r['id']}' == widget.cardId);
              return Wrap(
                spacing: AppSpace.lg,
                runSpacing: AppSpace.sm,
                children: [
                  for (final cur in ['USD', 'NIO'])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cur == 'USD' ? 'Dólares' : 'Córdobas'),
                        Text(
                          formatMoneyCents(
                            rows
                                .where((r) => r['currency'] == cur)
                                .fold<int>(
                                  0,
                                  (n, r) =>
                                      planningSum(n, moneyCents(r['current'])),
                                ),
                            cur,
                          ),
                          style: TextStyle(
                            fontSize: AppType.title,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CardCostsPage(initialCardId: widget.cardId),
                  ),
                );
                if (mounted) await widget.onRefresh();
              },
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Ver detalle'),
            ),
          ),
        ],
      ),
    ),
  );
}
