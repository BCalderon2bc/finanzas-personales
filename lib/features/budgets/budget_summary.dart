import '../../core/design_tokens.dart';
import '../../core/app_theme.dart' show appMuted, appPrimaryDeep, primaryColor;
import 'package:flutter/material.dart';
import '../../utils/money.dart';

class BudgetSummary extends StatelessWidget {
  const BudgetSummary({super.key, required this.budgets, required this.spent});
  final List<Map<String, dynamic>> budgets;
  final Map<String, int> spent;

  String money(int cents, String currency) => formatMoneyCents(cents, currency);

  Widget currencyCard(String currency) {
    final selected = budgets.where((b) => b['currency'] == currency).toList();
    final categories = <String>{};
    int limit = 0, used = 0, exceeded = 0;
    for (final budget in selected) {
      final amount = moneyCents(budget['budget_amount']);
      final key = '${budget['id']}';
      final expense = spent[key] ?? 0;
      limit += amount;
      if (categories.add(key)) used += expense;
      if (expense > amount) exceeded++;
    }
    final remaining = limit - used;
    final colors = remaining < 0
        ? const [Color(0xFF881337), Color(0xFFBE123C)]
        : [appPrimaryDeep, primaryColor];

    Widget detail(String label, int amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withAlpha(200),
              fontSize: AppType.caption,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              money(amount, currency),
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppType.body,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_outlined, color: Colors.white, size: 23),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  currency == 'USD' ? 'Dólares' : 'Córdobas',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppType.body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.sm,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(24),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  currency,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            remaining < 0 ? 'EXCESO NETO' : 'DISPONIBLE NETO',
            style: TextStyle(
              color: Colors.white.withAlpha(200),
              fontSize: AppType.caption,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              money(remaining.abs(), currency),
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppType.amount,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              detail('Presupuestado', limit),
              const SizedBox(width: AppSpace.md),
              detail('Gasto neto', used),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Divider(color: Colors.white.withAlpha(40), height: 1),
          const SizedBox(height: AppSpace.md),
          Text(
            selected.isEmpty
                ? 'Sin presupuestos en esta moneda'
                : '${selected.length} presupuestos · $exceeded excedidos',
            style: TextStyle(
              color: Colors.white.withAlpha(220),
              fontSize: AppType.caption,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (budgets.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final nio = currencyCard('NIO');
            final usd = currencyCard('USD');
            if (box.maxWidth < 700) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  nio,
                  const SizedBox(height: AppSpace.md),
                  usd,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: nio),
                const SizedBox(width: AppSpace.md),
                Expanded(child: usd),
              ],
            );
          },
        ),
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Text(
            'Incluye los presupuestos visibles y el gasto de cada uno en su período. '
            'El disponible neto puede coexistir con categorías excedidas.',
            style: TextStyle(
              color: appMuted,
              fontSize: AppType.caption,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
