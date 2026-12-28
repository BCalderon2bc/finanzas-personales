import 'app_motion.dart';
import 'package:flutter/material.dart';

class CollapsibleFilters extends StatelessWidget {
  const CollapsibleFilters({super.key, required this.children, this.summary});

  final List<Widget> children;
  final String? summary;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surface,
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      maintainState: true,
      expansionAnimationStyle: AnimationStyle(
        duration: appMotionDuration(context, milliseconds: 180),
        reverseDuration: appMotionDuration(context, milliseconds: 140),
        curve: Curves.easeOutCubic,
      ),
      collapsedBackgroundColor: Theme.of(
        context,
      ).colorScheme.primary.withAlpha(8),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      backgroundColor: Theme.of(context).colorScheme.surface,
      leading: const Icon(Icons.tune_rounded),
      title: const Text('Filtros'),
      subtitle: summary == null ? null : Text(summary!),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      children: children,
    ),
  );
}
