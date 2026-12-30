import '../../core/design_tokens.dart';
import '../../core/app_theme.dart'
    show appBorder, appMuted, appSurfaceSubtle, appText;
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../../widgets/category_style.dart';

class BudgetCard extends StatelessWidget {
  const BudgetCard({
    super.key,
    required this.name,
    required this.currency,
    required this.limitCents,
    required this.usedCents,
    this.onEdit,
    this.onDelete,
    this.categoryStyle,
  });
  final String name, currency;
  final int limitCents, usedCents;
  final VoidCallback? onEdit, onDelete;
  final Map<String, dynamic>? categoryStyle;

  String money(int cents) => formatMoneyCents(cents, currency);

  @override
  Widget build(BuildContext context) {
    final muted = appMuted;
    final border = appBorder;
    final remaining = limitCents - usedCents;
    final exceeded = remaining < 0;
    final ratio = limitCents > 0 ? usedCents / limitCents : 0.0;
    final nearLimit = !exceeded && limitCents > 0 && ratio >= 0.8;
    final color = exceeded
        ? const Color(0xFFB13D32)
        : nearLimit
        ? const Color(0xFF946200)
        : const Color(0xFF397455);

    final categoryAccent = categoryStyle == null
        ? color
        : categoryColor(categoryStyle?['color']);
    final categorySymbol = categoryStyle == null
        ? Icons.donut_large_rounded
        : categoryIcon(categoryStyle?['icon']);

    final status = exceeded
        ? 'Excedido'
        : usedCents < 0
        ? 'Devoluciones netas'
        : limitCents == 0
        ? 'Sin importe asignado'
        : nearLimit
        ? 'Cerca del límite'
        : 'Dentro del límite';
    final progress = limitCents > 0
        ? ratio.clamp(0.0, 1.0).toDouble()
        : usedCents > 0
        ? 1.0
        : 0.0;

    Widget detail(String label, int amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: muted, fontSize: AppType.caption),
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              money(amount),
              style: TextStyle(
                color: appText,
                fontSize: AppType.body,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: exceeded ? color.withAlpha(90) : border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(
                  color: categoryAccent.withAlpha(15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(categorySymbol, color: categoryAccent, size: 24),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w700,
                        color: appText,
                      ),
                    ),
                    const SizedBox(height: AppSpace.micro),
                    Text(
                      'Presupuesto mensual · $currency',
                      style: TextStyle(color: muted, fontSize: AppType.caption),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Editar presupuesto',
                onPressed: onEdit,
                icon: Icon(Icons.edit_outlined, color: muted, size: 20),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            exceeded ? 'EXCESO' : 'DISPONIBLE NETO',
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
              money(remaining.abs()),
              style: TextStyle(
                color: color,
                fontSize: AppType.amount,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: appSurfaceSubtle,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    detail('Asignado', limitCents),
                    const SizedBox(width: AppSpace.md),
                    detail('Gasto neto', usedCents),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 9,
                    color: color,
                    backgroundColor: border,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  limitCents > 0
                      ? '${(ratio * 100).toStringAsFixed(0)}% de gasto neto sobre el límite'
                      : 'Sin porcentaje: el límite asignado es cero',
                  style: TextStyle(color: muted, fontSize: AppType.caption),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.sm,
                ),
                decoration: BoxDecoration(
                  color: color.withAlpha(15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: muted),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Eliminar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
