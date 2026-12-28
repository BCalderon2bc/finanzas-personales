import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Deja espacio al título en móvil y conserva acciones, callbacks y anclas.
AppBar responsiveAppBar(
  BuildContext context, {
  Widget? title,
  Widget? leading,
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
}) {
  final media = MediaQuery.of(context);
  final scale = media.textScaler.scale(16) / 16;
  final compact =
      media.size.width < 600 || media.size.width / math.max(1.0, scale) < 600;
  final splitActions =
      compact &&
      ((actions?.length ?? 0) >= 3 ||
          (scale >= 1.5 && (actions?.length ?? 0) >= 2));
  final actionHeight = 52.0 * math.max(1.0, scale);
  final theme = Theme.of(context);
  final foreground =
      theme.appBarTheme.foregroundColor ?? theme.colorScheme.onSurface;
  final styledBottom = bottom == null
      ? null
      : PreferredSize(
          preferredSize: bottom.preferredSize,
          child: TabBarTheme(
            data: theme.tabBarTheme.copyWith(
              labelColor: foreground,
              unselectedLabelColor: foreground.withValues(alpha: .75),
              indicatorColor: foreground,
            ),
            child: bottom,
          ),
        );
  return AppBar(
    leading: leading,
    toolbarHeight: compact ? math.max(64, 52 * scale) : null,
    title: compact && title != null
        ? DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 19,
              height: 1.2,
              color: foreground,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            softWrap: true,
            child: title,
          )
        : title,
    actions: splitActions ? null : actions,
    bottom: !splitActions
        ? styledBottom
        : PreferredSize(
            preferredSize: Size.fromHeight(
              actionHeight + (bottom?.preferredSize.height ?? 0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: actionHeight,
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: math.max(0, box.maxWidth - 16),
                        ),
                        child: IconTheme.merge(
                          data: IconThemeData(color: foreground),
                          child: DefaultTextStyle.merge(
                            style: TextStyle(color: foreground),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: actions!,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (styledBottom != null) styledBottom,
              ],
            ),
          ),
  );
}
