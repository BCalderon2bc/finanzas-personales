import 'package:flutter/material.dart';
import '../core/design_tokens.dart';

/// A financial detail that lets long titles and amounts wrap on small screens.
/// Wide rows keep amounts aligned; narrow or enlarged text uses a vertical flow.
class FinancialValue extends StatelessWidget {
  const FinancialValue({
    super.key,
    required this.label,
    required this.value,
    this.description,
    this.onTap,
    this.valueColor,
  });
  final String label, value;
  final String? description;
  final VoidCallback? onTap;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale =
        MediaQuery.textScalerOf(context).scale(AppType.body) / AppType.body;
    return LayoutBuilder(
      builder: (context, box) {
        final horizontal = box.maxWidth >= 560 * textScale && value.length < 24;
        final caption = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (description != null && description!.isNotEmpty) ...[
              const SizedBox(height: AppSpace.micro),
              Text(description!, style: theme.textTheme.bodySmall),
            ],
          ],
        );
        final amount = Text(
          value,
          textAlign: horizontal ? TextAlign.end : TextAlign.start,
          style: theme.textTheme.titleLarge?.copyWith(
            color: valueColor ?? theme.colorScheme.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
        final details = horizontal
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: caption),
                  const SizedBox(width: AppSpace.md),
                  Flexible(child: amount),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  caption,
                  const SizedBox(height: AppSpace.micro),
                  amount,
                ],
              );
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(
                children: [
                  Expanded(child: details),
                  if (onTap != null) ...[
                    const SizedBox(width: AppSpace.sm),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.colorScheme.primary,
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
