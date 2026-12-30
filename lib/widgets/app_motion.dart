import '../core/design_tokens.dart';
import '../core/appearance.dart';
import 'motion_policy.dart';
export 'motion_policy.dart';
import 'package:flutter/material.dart';

bool appMotionEnabled(BuildContext context) => motionAllowed(
  enabled: AppearanceController.instance.motion,
  reducedBySystem: MediaQuery.disableAnimationsOf(context),
);
Duration appMotionDuration(
  BuildContext context, {
  int milliseconds = motionSelectionMs,
}) => Duration(
  milliseconds: motionMilliseconds(appMotionEnabled(context), milliseconds),
);

/// Conserva el foco, la barrera, Escape y SafeArea del diálogo de Material.
Future<T?> showAppMotionDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  animationStyle: AnimationStyle(
    duration: appMotionDuration(context, milliseconds: 220),
    reverseDuration: appMotionDuration(context, milliseconds: 150),
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  ),
  builder: builder,
);

/// Transición solo al cambiar la selección, sin animar cada reconstrucción.
class AppSelectionTransition extends StatelessWidget {
  const AppSelectionTransition({
    super.key,
    required this.selection,
    required this.child,
  });
  final String selection;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: appMotionDuration(context),
    reverseDuration: appMotionDuration(context, milliseconds: 150),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topLeft,
      children: [
        for (final old in previous)
          ExcludeFocus(
            child: ExcludeSemantics(child: IgnorePointer(child: old)),
          ),
        if (current != null) current,
      ],
    ),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.015, 0),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
    child: KeyedSubtree(key: ValueKey(selection), child: child),
  );
}

/// Solo para operaciones ya confirmadas; no retrasa ni repite escrituras.
void showAppSuccess(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.8, end: 1),
            duration: appMotionDuration(context, milliseconds: 180),
            curve: Curves.easeOutCubic,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Icon(
              Icons.check_circle_outline_rounded,
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(message)),
        ],
      ),
    ),
    snackBarAnimationStyle: AnimationStyle(
      duration: appMotionDuration(context, milliseconds: 180),
      reverseDuration: appMotionDuration(context, milliseconds: 150),
    ),
  );
}

/// Entrada corta de una cabecera o bloque pequeño. No usar sobre historiales.
/// TweenAnimationBuilder conserva su progreso cuando el padre se reconstruye.
class AppReveal extends StatelessWidget {
  const AppReveal({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!appMotionEnabled(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: appMotionDuration(context, milliseconds: motionEntranceMs),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, 8 * (1 - value)),
        child: Opacity(
          opacity: value,
          alwaysIncludeSemantics: true,
          child: child,
        ),
      ),
    );
  }
}

/// Respuesta al ratón/toque. El hijo recibe el gesto y ejecuta su acción normalmente.
/// Solo el transform cambia por frame; no se reconstruyen gráficos ni se ejecutan consultas.
class AppInteractiveSurface extends StatefulWidget {
  const AppInteractiveSurface({
    super.key,
    required this.child,
    this.enabled = true,
  });
  final Widget child;
  final bool enabled;
  @override
  State<AppInteractiveSurface> createState() => _AppInteractiveSurfaceState();
}

class _AppInteractiveSurfaceState extends State<AppInteractiveSurface> {
  bool hovered = false, pressed = false;
  @override
  void didUpdateWidget(covariant AppInteractiveSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      hovered = false;
      pressed = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!appMotionEnabled(context)) {
      hovered = false;
      pressed = false;
    }
  }

  void change({bool? hover, bool? press}) {
    if (!mounted) return;
    if ((hover == null || hover == hovered) &&
        (press == null || press == pressed))
      return;
    setState(() {
      hovered = hover ?? hovered;
      pressed = press ?? pressed;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !appMotionEnabled(context)) return widget.child;
    return MouseRegion(
      onEnter: (_) => change(hover: true),
      onExit: (_) => change(hover: false, press: false),
      child: Listener(
        onPointerDown: (_) => change(press: true),
        onPointerUp: (_) => change(press: false),
        onPointerCancel: (_) => change(press: false),
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            begin: 0,
            end: pressed
                ? -.5
                : hovered
                ? 1
                : 0,
          ),
          duration: appMotionDuration(context, milliseconds: motionFeedbackMs),
          curve: Curves.easeOutCubic,
          child: RepaintBoundary(child: widget.child),
          builder: (context, value, child) =>
              Transform.translate(offset: Offset(0, -2 * value), child: child),
        ),
      ),
    );
  }
}

/// Usa el controlador de Navigator. No crea temporizadores ni controladores por página.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!appMotionEnabled(context)) return child;
    final eased = animation.drive(
      CurveTween(curve: const Interval(0, .72, curve: Curves.easeOutCubic)),
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(.018, 0),
        end: Offset.zero,
      ).animate(eased),
      child: FadeTransition(
        opacity: Tween<double>(begin: .88, end: 1).animate(eased),
        alwaysIncludeSemantics: true,
        child: child,
      ),
    );
  }
}
