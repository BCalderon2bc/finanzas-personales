import '../../../core/design_tokens.dart';
import '../briefs/financial_brief.dart';
import 'package:flutter/material.dart';
import 'insight_logic.dart';
import 'insight_panels.dart';
import 'insight_repository.dart';

class InsightsBrowser extends StatefulWidget {
  const InsightsBrowser({
    super.key,
    required this.repository,
    required this.revision,
    this.initialKind,
  });
  final String? initialKind;
  final InsightRepository repository;
  final Object revision;
  @override
  State<InsightsBrowser> createState() => _InsightsBrowserState();
}

class _InsightsBrowserState extends State<InsightsBrowser> {
  String selected = 'comparison';
  @override
  void initState() {
    super.initState();
    if (insightTitles.containsKey(widget.initialKind))
      selected = widget.initialKind!;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Entiende tus números',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: AppSpace.sm),
      const Text(
        'Elige un resumen. Cada uno conserva su filtro; solo se consulta el que abres. Comparación mensual, patrimonio y calendario también están en Inicio.',
      ),
      const SizedBox(height: AppSpace.md),
      DropdownButtonFormField<String>(
        initialValue: selected,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Resumen'),
        items: [
          for (final e in insightTitles.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) setState(() => selected = v);
        },
      ),
      const SizedBox(height: AppSpace.md),
      if ({'income_use', 'growth'}.contains(selected))
        FinancialBrief(
          key: ValueKey(selected),
          kind: selected,
          repository: widget.repository,
          revision: widget.revision,
        )
      else
        InsightPanel(
          key: ValueKey(selected),
          kind: selected,
          repository: widget.repository,
          revision: widget.revision,
        ),
    ],
  );
}
