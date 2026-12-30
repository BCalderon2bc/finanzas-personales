import '../../core/design_tokens.dart';
import '../../core/app_theme.dart' show appMuted, appSurfaceMuted, primaryColor;
import 'package:flutter/material.dart';
import 'dashboard_overview.dart';

class DashboardMonthlyBalance extends StatelessWidget {
  const DashboardMonthlyBalance({
    super.key,
    required this.data,
    required this.currency,
  });
  final DashboardOverview data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final summary = data.currencies[currency]!;
    final income = summary.income;
    final expense = summary.expense;
    final net = income - expense;
    final difference = net - summary.previousNet;
    final maximum = [
      income.abs(),
      expense.abs(),
    ].reduce((a, b) => a > b ? a : b);
    final positive = net >= 0;
    final color = positive ? const Color(0xFF397455) : const Color(0xFFB13D32);

    Widget bar(String label, int amount, Color color) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: TextStyle(color: appMuted)),
              ),
              Text(
                dashboardMoney(amount, currency),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: maximum == 0 ? 0 : amount.abs() / maximum,
              minHeight: 10,
              backgroundColor: appSurfaceMuted,
              color: color,
            ),
          ),
        ],
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart_rounded, color: primaryColor),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    'Balance del período',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.micro),
            Text(data.period.label, style: TextStyle(color: appMuted)),
            const SizedBox(height: AppSpace.lg),
            bar('Ingresos', income, const Color(0xFF397455)),
            bar(
              expense < 0
                  ? 'Gastos netos · devoluciones superiores'
                  : 'Gastos netos',
              expense,
              const Color(0xFFA45F48),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: positive
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Resultado: ingresos menos gastos',
                    style: TextStyle(color: color),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    dashboardMoney(net, currency),
                    style: TextStyle(
                      color: color,
                      fontSize: AppType.title,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    difference == 0
                        ? 'Sin diferencia frente al período anterior.'
                        : '${difference > 0 ? 'Mejoró' : 'Disminuyó'} '
                              '${dashboardMoney(difference.abs(), currency)} '
                              'frente al período anterior.',
                    style: TextStyle(color: appMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              'Las barras comparan magnitudes. El resultado excluye transferencias y pagos de capital.',
              style: TextStyle(color: appMuted, fontSize: AppType.caption),
            ),
          ],
        ),
      ),
    );
  }
}
