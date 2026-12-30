import '../core/design_tokens.dart';
import 'package:flutter/material.dart';
import 'adaptive_layout.dart';
import 'app_motion.dart';

class PageIntro extends StatelessWidget {
  const PageIntro({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title, description;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), compact = compactLayout(context);
    final colors = theme.colorScheme;
    return AppReveal(
      key: ValueKey(title),
      child: Padding(
        padding: EdgeInsets.only(bottom: compact ? AppSpace.md : AppSpace.lg),
        child: Container(
          padding: EdgeInsets.all(compact ? AppSpace.md : AppSpace.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color.lerp(colors.primaryContainer, colors.surface, .35)!,
                colors.surface,
              ],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.all(compact ? AppSpace.sm : AppSpace.md),
                decoration: BoxDecoration(
                  color: colors.primary.withAlpha(17),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  size: compact ? 22 : 26,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: compact
                          ? theme.textTheme.titleMedium
                          : theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
