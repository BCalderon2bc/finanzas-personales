import '../core/design_tokens.dart';
import 'app_motion.dart';
import '../core/app_theme.dart' show appSurfaceMuted;
import 'package:flutter/material.dart';

class DashboardTile extends StatelessWidget {
  const DashboardTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.enabled = true,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppInteractiveSurface(
      enabled: enabled && onTap != null,
      child: Card(
        margin: const EdgeInsets.only(bottom: AppSpace.md),
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: enabled
                        ? colors.primary.withAlpha(20)
                        : appSurfaceMuted,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    icon,
                    color: enabled ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: enabled
                              ? colors.onSurface
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpace.micro),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Icon(
                  enabled ? Icons.chevron_right_rounded : Icons.lock_outline,
                  color: colors.onSurfaceVariant,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
