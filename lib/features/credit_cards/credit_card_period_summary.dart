import '../../core/design_tokens.dart';
import '../../core/status_colors.dart';
import 'package:flutter/material.dart';

import '../../data/card_statement_logic.dart';
import '../../widgets/adaptive_layout.dart';
import '../../utils/money.dart';
import 'credit_card_balances.dart';

class CreditCardPeriodSummary extends StatelessWidget {
  const CreditCardPeriodSummary({
    super.key,
    required this.cardId,
    required this.data,
    required this.onManage,
  });

  final String cardId;
  final CardStatementData data;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final current = data.currentFor(cardId);
    final first = current.firstOrNull;
    final sharedDates =
        first != null &&
        current.every(
          (row) =>
              row['closing_date'] == first['closing_date'] &&
              row['due_date'] == first['due_date'] &&
              row['bonus_payment_date'] == first['bonus_payment_date'],
        );
    final theme = Theme.of(context);
    final now = DateTime.now();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    'Cortes de esta tarjeta',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: onManage,
                  child: const Text('Ver cortes y pagos'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            if (first == null)
              const Text('Esta tarjeta no tiene cortes vigentes.'),
            if (first != null && sharedDates) ...[
              const SizedBox(height: AppSpace.sm),
              _StatementDates(statement: first),
            ],
            if (current.isNotEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              AdaptiveColumns(
                minColumnWidth: 280,
                children: [
                  for (final statement in current)
                    _CurrencyPeriod(
                      key: ValueKey(statement['id']),
                      progress: data.progress(statement),
                      showDates: !sharedDates,
                      now: now,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatementDates extends StatelessWidget {
  const _StatementDates({required this.statement});

  final Map<String, dynamic> statement;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpace.md,
    runSpacing: AppSpace.micro,
    children: [
      Text(
        'Fecha máxima de pago · ${shortStatementDate(statement['due_date'])}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      Text('Corte · ${shortStatementDate(statement['closing_date'])}'),
      if (statement['bonus_payment_date'] != null)
        Text(
          'Para bonificar · ${shortStatementDate(statement['bonus_payment_date'])}',
        ),
    ],
  );
}

class _CurrencyPeriod extends StatelessWidget {
  const _CurrencyPeriod({
    super.key,
    required this.progress,
    required this.showDates,
    required this.now,
  });

  final StatementProgress progress;
  final bool showDates;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final statement = progress.statement;
    final currency = '${statement['currency']}';
    final theme = Theme.of(context);
    final due = statementDate(statement['due_date']);
    final past = due != null && daysUntil(due, now) < 0;
    final late = past && (progress.minimumRemaining ?? 0) > 0;
    final status = !progress.known
        ? 'Por revisar'
        : progress.settled
        ? 'Corte cubierto'
        : late
        ? 'Mínimo vencido'
        : progress.minimumRemaining == 0
        ? 'Mínimo cubierto'
        : past
        ? 'Fecha de pago pasada'
        : 'Vigente';
    final stateColor = appDueColor(due, settled: progress.settled, now: now);
    return Material(
      color: stateColor.withValues(alpha: .06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: stateColor.withValues(alpha: .3)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          AppSpace.md,
          AppSpace.md,
          AppSpace.micro,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                Text(
                  currency == 'USD' ? 'Dólares · USD' : 'Córdobas · NIO',
                  style: theme.textTheme.titleMedium,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: stateColor.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.sm,
                      vertical: AppSpace.micro,
                    ),
                    child: Text(
                      status,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: stateColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            AdaptiveColumns(
              minColumnWidth: 130,
              spacing: AppSpace.sm,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mínimo pendiente', style: theme.textTheme.bodySmall),
                    Text(
                      statement['minimum_due'] == null
                          ? 'Sin registrar'
                          : cardMoney(progress.minimumRemaining, currency),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Saldo pendiente', style: theme.textTheme.bodySmall),
                    Text(
                      cardMoney(progress.remaining, currency),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (showDates) ...[
              const SizedBox(height: AppSpace.sm),
              _StatementDates(statement: statement),
            ],
            const SizedBox(height: AppSpace.sm),
            Text('Saldo al corte · ${cardMoney(progress.balance, currency)}'),
            ExpansionTile(
              initiallyExpanded: false,
              dense: false,
              visualDensity: VisualDensity.compact,
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpace.sm),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: const Text('Ver desglose'),
              children: [
                Text(
                  'Mínimo informado · ${statement['minimum_due'] == null ? 'Sin registrar' : cardMoney(moneyCents(statement['minimum_due']), currency)}',
                ),
                Text(
                  'Pagos vinculados · ${cardMoney(progress.paid, currency)}',
                ),
                if (progress.balanceCredit > 0)
                  Text(
                    'Reversiones al saldo · ${cardMoney(progress.balanceCredit, currency)}',
                  ),
                if (progress.minimumCredit > 0)
                  Text(
                    'Reversiones al mínimo · ${cardMoney(progress.minimumCredit, currency)}',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
