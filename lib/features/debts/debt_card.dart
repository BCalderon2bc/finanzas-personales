import '../../core/design_tokens.dart';
import '../../core/status_colors.dart';
import '../../core/app_theme.dart'
    show appBorder, appMuted, appSurfaceSubtle, appText;
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import 'debt_due_status.dart';

class DebtCard extends StatelessWidget {
  const DebtCard({
    super.key,
    required this.debt,
    required this.paidCents,
    this.onEdit,
    this.onHistory,
    this.onPayment,
    this.onSimulate,
    this.onInstallments,
    this.nextInstallmentLabel,
  });
  final Map<String, dynamic> debt;
  final int paidCents;
  final VoidCallback? onEdit, onHistory, onPayment, onSimulate, onInstallments;
  final String? nextInstallmentLabel;

  String money(int cents) =>
      formatMoneyCents(cents, debt['currency']?.toString() ?? 'NIO');

  Widget badge(String text, IconData icon, Color color) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.sm,
      vertical: AppSpace.sm,
    ),
    decoration: BoxDecoration(
      color: color.withAlpha(15),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 15),
        const SizedBox(width: AppSpace.sm),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: AppType.caption,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget amountDetail(String label, int amount) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(color: appMuted, fontSize: AppType.caption),
      ),
      const SizedBox(height: AppSpace.sm),
      Align(
        alignment: Alignment.centerLeft,
        child: Text(
          money(amount),
          style: TextStyle(
            color: appText,
            fontSize: AppType.section,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF397455);
    const red = Color(0xFFB13D32);
    const amber = Color(0xFF946200);
    final muted = appMuted;
    final border = appBorder;
    final original = moneyCents(debt['original_amount']);
    final pending = debt['status'] == 'paid' ? 0 : original - paidCents;
    final status = debt['status']?.toString().trim().toLowerCase() ?? '';
    final creditor = debt['creditor_name']?.toString().trim() ?? '';
    final due = debtDueStatus(debt, paidCents, DateTime.now());
    final date = DateTime.tryParse('${debt['due_date']}');
    final progress = original > 0
        ? (paidCents / original).clamp(0.0, 1.0).toDouble()
        : 0.0;
    const labels = {
      'active': 'Activa',
      'overdue': 'Vencida',
      'paused': 'Pausada',
      'paid': 'Saldada',
      'cancelled': 'Cancelada',
    };
    final color = pending < 0
        ? red
        : status == 'paid'
        ? green
        : status == 'paused' || status == 'cancelled'
        ? muted
        : due == DebtDueStatus.overdue || status == 'overdue'
        ? red
        : due == DebtDueStatus.today
        ? amber
        : appDueColor(date);
    final icon = status == 'paid'
        ? Icons.task_alt_rounded
        : status == 'paused'
        ? Icons.pause_circle_outline
        : status == 'cancelled'
        ? Icons.cancel_outlined
        : Icons.account_balance_outlined;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpace.md),
                      decoration: BoxDecoration(
                        color: color.withAlpha(15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            debt['description']?.toString() ?? 'Deuda',
                            style: TextStyle(
                              fontSize: AppType.body,
                              fontWeight: FontWeight.w700,
                              color: appText,
                            ),
                          ),
                          if (creditor.isNotEmpty) ...[
                            const SizedBox(height: AppSpace.micro),
                            Text(
                              creditor,
                              style: TextStyle(
                                color: muted,
                                fontSize: AppType.caption,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Editar deuda',
                      onPressed: onEdit,
                      icon: Icon(Icons.more_horiz_rounded, color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    badge(labels[status] ?? status, icon, color),
                    if (date != null)
                      badge(
                        '${date.day.toString().padLeft(2, '0')}/'
                        '${date.month.toString().padLeft(2, '0')}/${date.year}',
                        Icons.event_outlined,
                        muted,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                Text(
                  'CAPITAL PENDIENTE',
                  style: TextStyle(
                    color: muted,
                    fontSize: AppType.caption,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    money(pending),
                    style: TextStyle(
                      fontSize: AppType.amount,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  'No incluye intereses ni comisiones.',
                  style: TextStyle(color: muted, fontSize: AppType.caption),
                ),
                if (pending < 0) ...[
                  const SizedBox(height: AppSpace.sm),
                  const Text(
                    'Revisa los abonos: superan el capital original.',
                    style: TextStyle(color: red, fontSize: AppType.caption),
                  ),
                ],
                const SizedBox(height: AppSpace.lg),
                Container(
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: appSurfaceSubtle,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: amountDetail('Capital original', original),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: amountDetail('Abonado a capital', paidCents),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.md),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          color: color,
                          backgroundColor: border,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${(progress * 100).toStringAsFixed(0)}% del capital abonado',
                          style: TextStyle(
                            color: muted,
                            fontSize: AppType.caption,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (due != DebtDueStatus.none) ...[
                  const SizedBox(height: AppSpace.md),
                  badge(
                    due == DebtDueStatus.overdue
                        ? 'El capital tiene vencimiento pendiente'
                        : 'El capital vence hoy',
                    Icons.notification_important_outlined,
                    due == DebtDueStatus.overdue ? red : amber,
                  ),
                ],
                if (nextInstallmentLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: Text(
                      nextInstallmentLabel!,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppType.caption,
                      ),
                    ),
                  ),
                Divider(height: 30, color: border),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    if (onInstallments != null)
                      OutlinedButton.icon(
                        onPressed: onInstallments,
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 19,
                        ),
                        label: const Text('Cuotas'),
                      ),
                    TextButton.icon(
                      onPressed: onHistory,
                      icon: const Icon(Icons.history_rounded, size: 19),
                      label: const Text('Abonos'),
                    ),
                    if (pending > 0 && status != 'cancelled')
                      OutlinedButton.icon(
                        onPressed: onSimulate,
                        icon: const Icon(Icons.calculate_outlined, size: 19),
                        label: const Text('Simular'),
                      ),
                    if (['active', 'overdue'].contains(status))
                      FilledButton.icon(
                        onPressed: onPayment,
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('Abonar'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
