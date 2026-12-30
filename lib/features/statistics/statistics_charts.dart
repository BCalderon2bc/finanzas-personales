import '../../core/design_tokens.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../../core/app_theme.dart' show primaryColor;

const incomeColor = Color(0xFF277354);
const expenseColor = Color(0xFFB14838);
List<Color> get categoryColors => [
  primaryColor,
  Color(0xFFB14838),
  Color(0xFF277354),
  Color(0xFF7554A3),
  Color(0xFF986416),
  Color(0xFF417885),
];

class StatisticsBars extends StatelessWidget {
  const StatisticsBars({super.key, required this.rows, required this.currency});
  final List<({String label, int cents, Color color})> rows;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final maximum = rows.fold(1, (max, row) => math.max(max, row.cents.abs()));
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.micro,
                  children: [
                    Text(row.label),
                    Text(formatMoneyCents(row.cents, currency)),
                  ],
                ),
                const SizedBox(height: AppSpace.micro),
                LinearProgressIndicator(
                  value: row.cents.abs() / maximum,
                  color: row.color,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class ExpensePie extends StatelessWidget {
  const ExpensePie({
    super.key,
    required this.categories,
    required this.currency,
  });
  final List<MapEntry<String, int>> categories;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final total = categories.fold(0, (sum, entry) => sum + entry.value);
    final items = categories.take(5).toList();
    if (categories.length > 5) {
      items.add(
        MapEntry(
          'Otras categorías',
          categories.skip(5).fold(0, (sum, entry) => sum + entry.value),
        ),
      );
    }
    if (items.isEmpty || total <= 0) return const SizedBox.shrink();

    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.micro),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpace.sm,
                    right: AppSpace.sm,
                  ),
                  child: Icon(Icons.circle, size: 9, color: categoryColors[i]),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].key),
                      Text(
                        '${formatMoneyCents(items[i].value, currency)} · ${(100 * items[i].value / total).toStringAsFixed(1)} %',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (items.length == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          legend,
          const SizedBox(height: AppSpace.sm),
          LinearProgressIndicator(
            value: 1,
            color: categoryColors.first,
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final horizontal = constraints.maxWidth >= 340 * scale;
        final diameter = math.min(
          constraints.maxWidth,
          horizontal ? 112.0 : 128.0,
        );
        final pie = SizedBox.square(
          dimension: diameter,
          child: CustomPaint(
            painter: _PiePainter(
              items.map((entry) => entry.value / total).toList(),
            ),
          ),
        );
        if (horizontal) {
          return Row(
            children: [
              pie,
              const SizedBox(width: AppSpace.md),
              Expanded(child: legend),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: pie),
            const SizedBox(height: AppSpace.sm),
            legend,
          ],
        );
      },
    );
  }
}

class _PiePainter extends CustomPainter {
  const _PiePainter(this.shares);
  final List<double> shares;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    var start = -math.pi / 2;
    for (var i = 0; i < shares.length; i++) {
      final sweep = shares[i] * 2 * math.pi;
      canvas.drawArc(
        rect,
        start,
        sweep,
        true,
        Paint()..color = categoryColors[i],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) =>
      oldDelegate.shares != shares;
}

/// Gráfico mensual de barras para comparar la evolución de un importe.
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({
    super.key,
    required this.title,
    required this.values,
    required this.currency,
    required this.color,
    this.detail,
  });

  final String title;
  final List<({String label, int cents})> values;
  final String currency;
  final Color color;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final nonEmpty = values.any((value) => value.cents != 0);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (detail != null) ...[
              const SizedBox(height: AppSpace.micro),
              Text(detail!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: AppSpace.md),
            if (!nonEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.xl),
                child: Text(
                  'No hay datos para mostrar en este período.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              SizedBox(
                height:
                    230 *
                    math.max(
                      1,
                      MediaQuery.textScalerOf(context).scale(12) / 12,
                    ),
                child: CustomPaint(
                  painter: _MonthlyBarsPainter(
                    textScaler: MediaQuery.textScalerOf(context),
                    values: values,
                    currency: currency,
                    color: color,
                    textColor: Theme.of(context).colorScheme.onSurfaceVariant,
                    gridColor: Theme.of(context).dividerColor,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyBarsPainter extends CustomPainter {
  const _MonthlyBarsPainter({
    required this.textScaler,
    required this.values,
    required this.currency,
    required this.color,
    required this.textColor,
    required this.gridColor,
  });

  final List<({String label, int cents})> values;
  final String currency;
  final Color color, textColor, gridColor;
  final TextScaler textScaler;

  String compact(int cents) => formatMoneyCents(cents, currency);

  void drawText(
    Canvas canvas,
    String value,
    Offset offset,
    TextStyle style, {
    double? maxWidth,
  }) {
    final painter = TextPainter(
      textScaler: textScaler,
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth ?? double.infinity);
    painter.paint(canvas, offset);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final scale = math.max(1.0, textScaler.scale(12) / 12);
    final left = math.min(size.width * .36, 78.0 * scale);
    const right = 8.0, top = 18.0;
    final bottom = 34.0 * scale;
    final chartWidth = math.max(1.0, size.width - left - right);
    final chartHeight = math.max(1.0, size.height - top - bottom);
    final maxValue = values.fold<int>(1, (m, v) => math.max(m, v.cents.abs()));
    final grid = Paint()
      ..color = gridColor.withAlpha(110)
      ..strokeWidth = 1;
    final axisStyle = TextStyle(color: textColor, fontSize: AppType.caption);
    for (var i = 0; i <= 3; i++) {
      final y = top + chartHeight * i / 3;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      final value = (maxValue * (3 - i) / 3).round();
      drawText(
        canvas,
        compact(value),
        Offset(0, y - 6),
        axisStyle,
        maxWidth: left - 7,
      );
    }
    final slot = chartWidth / values.length;
    final barWidth = math.min(34.0, slot * .58);
    final barPaint = Paint()..color = color.withAlpha(190);
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      final barHeight = chartHeight * value.cents.abs() / maxValue;
      final x = left + slot * i + (slot - barWidth) / 2;
      final y = top + chartHeight - barHeight;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        const Radius.circular(5),
      );
      canvas.drawRRect(rect, barPaint);
      canvas.drawCircle(
        Offset(x + barWidth / 2, y),
        4,
        Paint()..color = color.withAlpha(225),
      );
      final label = value.label;
      final stride = math.max(1, (54 * scale / slot).ceil());
      if (i % stride != 0 && i != values.length - 1) continue;
      final labelStyle = TextStyle(color: textColor, fontSize: AppType.caption);
      final labelPainter = TextPainter(
        textScaler: textScaler,
        text: TextSpan(text: label, style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: math.max(22, slot - 2));
      labelPainter.paint(
        canvas,
        Offset(
          left + slot * i + (slot - labelPainter.width) / 2,
          size.height - bottom + 9,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyBarsPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.currency != currency ||
      oldDelegate.color != color ||
      oldDelegate.textColor != textColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.textScaler != textScaler;
}
