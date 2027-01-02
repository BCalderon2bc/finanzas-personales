import '../../widgets/single_line_amount.dart';
import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';

import '../../utils/money.dart';
import '../../widgets/category_style.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    this.receiptCount = 0,
    required this.transaction,
    required this.label,
    required this.account,
    required this.destination,
    required this.category,
    this.categoryStyle,
    this.onTap,
    this.displayAmount,
    this.displayCurrency,
    this.displayIncoming,
  });

  final Map<String, dynamic> transaction;
  final int receiptCount;
  final Map<String, dynamic>? categoryStyle;
  final String label, account, destination, category;
  final VoidCallback? onTap;
  final int? displayAmount;
  final String? displayCurrency;
  final bool? displayIncoming;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final type = transaction['transaction_type'];
    final income = displayIncoming ?? (type == 'income' || type == 'deposit');
    final expense = displayIncoming != null
        ? !displayIncoming!
        : [
            'expense',
            'withdrawal',
            'card_payment',
            'debt_payment',
          ].contains(type);
    final external = [
      'credit_card_payment',
      'debt_payment',
      'receivable_loan',
    ].contains(transaction['source']);
    final color = income
        ? const Color(0xFF397455)
        : expense
        ? colors.error
        : colors.primary;
    final icon = switch (type) {
      'card_payment' => Icons.credit_card_outlined,
      'debt_payment' => Icons.payments_outlined,
      'transfer' => Icons.swap_horiz_rounded,
      'income' || 'deposit' => Icons.south_west_rounded,
      'expense' || 'withdrawal' => Icons.north_east_rounded,
      _ => Icons.receipt_long_outlined,
    };
    final styledCategory = categoryStyle;
    final useCategory =
        styledCategory != null && (type == 'income' || type == 'expense');
    final visualColor = useCategory
        ? categoryColor(styledCategory['color'], income: income)
        : color;
    final visualIcon = useCategory
        ? categoryIcon(styledCategory['icon'])
        : icon;
    final description = transaction['description']?.toString().trim() ?? '';
    final accountLabel = type == 'transfer'
        ? '$account → $destination'
        : account;
    final currency =
        displayCurrency ?? transaction['currency']?.toString() ?? 'NIO';
    final cents = displayAmount ?? moneyCents(transaction['amount']);
    final date = DateTime.tryParse(
      '${transaction['transaction_date']}',
    )?.toLocal();
    final dateLabel = date == null
        ? 'Sin fecha'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    final sign = income
        ? '+'
        : expense
        ? '−'
        : '';
    const paymentPrefix = 'Pago de tarjeta: ';
    final paymentCard =
        type == 'card_payment' && description.startsWith(paymentPrefix)
        ? description.substring(paymentPrefix.length)
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compactPayment =
            paymentCard != null &&
            constraints.maxWidth < MediaQuery.textScalerOf(context).scale(520);
        final title = compactPayment || description.isEmpty
            ? label
            : description;
        final subtitle = [
          if (description.isNotEmpty && !compactPayment) label,
          if (category.isNotEmpty) category,
        ].join(' · ');
        return Card(
          margin: const EdgeInsets.only(bottom: AppSpace.sm),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(visualIcon, color: visualColor, size: 19),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(title, style: theme.textTheme.titleMedium),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Flexible(
                        child: SingleLineAmount(
                          text:
                              '$sign${formatRecordMoneyCents(cents, currency)}',
                          alignment: AlignmentDirectional.centerEnd,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (onTap != null)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.onSurfaceVariant,
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  if (compactPayment) ...[
                    Text(paymentCard, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: AppSpace.sm),
                  ],
                  Text(dateLabel, style: theme.textTheme.bodySmall),
                  Text(accountLabel),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  if (external)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: Text(
                          type == 'withdrawal'
                              ? 'Ver préstamo vinculado'
                              : 'Ver pago vinculado',
                        ),
                      ),
                    ),
                  if (receiptCount > 0) ...[
                    const SizedBox(height: AppSpace.sm),
                    Text.rich(
                      TextSpan(
                        children: [
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Icon(
                              Icons.attach_file,
                              color: colors.onSurfaceVariant,
                              size: 16,
                            ),
                          ),
                          TextSpan(
                            text: receiptCount == 1
                                ? '  1 comprobante'
                                : '  $receiptCount comprobantes',
                          ),
                        ],
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
