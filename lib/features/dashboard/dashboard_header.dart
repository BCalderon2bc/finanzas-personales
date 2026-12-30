import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';

import '../../widgets/adaptive_layout.dart';
import 'dashboard_period.dart';

class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.period,
    required this.currency,
    required this.loading,
    required this.onFrom,
    required this.onUntil,
    required this.onCurrent,
    required this.onCurrencyChanged,
  });

  final DashboardPeriod period;
  final String currency;
  final bool loading;
  final VoidCallback onFrom, onUntil, onCurrent;
  final ValueChanged<String> onCurrencyChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget dateButton(String title, DateTime date, VoidCallback onTap) =>
        OutlinedButton(
          onPressed: loading ? null : onTap,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.sm,
              vertical: AppSpace.sm,
            ),
            minimumSize: const Size(0, 44),
          ),
          child: Text(
            '$title · ${DashboardPeriod.dateLabel(date)}',
            textAlign: TextAlign.center,
          ),
        );

    final dates = AdaptiveColumns(
      minColumnWidth: 130,
      spacing: AppSpace.sm,
      children: [
        dateButton('Desde', period.start, onFrom),
        dateButton('Hasta', period.end, onUntil),
      ],
    );
    final options = Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.micro,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<String>(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith<Color?>(
              (states) =>
                  states.contains(WidgetState.selected) ? colors.primary : null,
            ),
            foregroundColor: WidgetStateProperty.resolveWith<Color?>(
              (states) => states.contains(WidgetState.selected)
                  ? colors.onPrimary
                  : null,
            ),
          ),
          segments: const [
            ButtonSegment(value: 'NIO', label: Text('Córdobas')),
            ButtonSegment(value: 'USD', label: Text('Dólares')),
          ],
          selected: {currency},
          onSelectionChanged: (values) => onCurrencyChanged(values.first),
        ),
        TextButton(
          onPressed: loading ? null : onCurrent,
          child: const Text('Mes actual'),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.date_range_outlined, size: 18, color: colors.primary),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'Período del análisis',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              if (constraints.maxWidth >= 740 * scale.clamp(1, 1.6)) {
                return Row(
                  children: [
                    SizedBox(
                      width: 340.0 * scale.clamp(1.0, 1.6),
                      child: dates,
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(child: options),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  dates,
                  const SizedBox(height: AppSpace.micro),
                  options,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
