import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../data/exchange_rate.dart';
import 'expense_report_widgets.dart';

class CategoryExpensesDialog extends StatelessWidget {
  const CategoryExpensesDialog({
    super.key,
    required this.name,
    required this.currency,
    required this.expenses,
    this.exchangeRate,
  });
  final String name, currency;
  final ExchangeRate? exchangeRate;
  final List<Map<String, dynamic>> expenses;

  @override
  Widget build(BuildContext context) {
    final rows = List<Map<String, dynamic>>.from(expenses)
      ..sort((a, b) {
        final first = DateTime.tryParse('${a['transaction_date']}');
        final second = DateTime.tryParse('${b['transaction_date']}');
        if (first == null) return second == null ? 0 : 1;
        if (second == null) return -1;
        return second.compareTo(first);
      });
    int charges = 0, refunds = 0;
    for (final tx in rows) {
      final amount = expenseReportAmount(tx, currency, exchangeRate);
      if (amount < 0) {
        refunds += -amount;
      } else {
        charges += amount;
      }
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.md),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 580,
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.md,
                AppSpace.sm,
                AppSpace.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: AppType.section,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.micro,
                  AppSpace.lg,
                  AppSpace.lg,
                ),
                children: [
                  ExpenseReportSummary(
                    currency: currency,
                    chargesCents: charges,
                    refundsCents: refunds,
                    count: rows.length,
                    compact: true,
                  ),
                  const SizedBox(height: AppSpace.lg),
                  const Text(
                    'Detalle de movimientos',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpace.md),
                  if (rows.isEmpty)
                    const Text('No hay movimientos para mostrar.'),
                  ...rows.map(
                    (tx) => ExpenseDetailTile(
                      transaction: tx,
                      currency: currency,
                      exchangeRate: exchangeRate,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
