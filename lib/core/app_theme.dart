import 'design_tokens.dart';
import '../widgets/app_motion.dart' show AppPageTransitionsBuilder;
import 'appearance.dart';
import 'package:flutter/material.dart';

Color get appNavy => AppearanceController.instance.palette.navigation;
Color get appNavigationText => const Color(0xFFE4ECF1);
Color get appNavigationSelection =>
    AppearanceController.instance.palette.selection;
Color get primaryColor => AppearanceController.instance.palette.primary;
Color get appBackground => AppearanceController.instance.palette.background;
Color get appText => const Color(0xFF253543);
Color get appPrimaryDeep => AppearanceController.instance.palette.navigation;
Color get appSurfaceSubtle => Color.lerp(
  Colors.white,
  AppearanceController.instance.palette.background,
  .5,
)!;
Color get appSurfaceMuted => AppearanceController.instance.palette.tint;
Color get appPrimaryTint => AppearanceController.instance.palette.tint;
Color get appMuted => const Color(0xFF5D6C73);
Color get appBorder => Color.lerp(
  AppearanceController.instance.palette.primary,
  Colors.white,
  .82,
)!;
const appPositive = Color(0xFF397455);
const appDueToday = Color(0xFFA65322);
const appWarning = Color(0xFF946200);
const appNegative = Color(0xFFB13D32);

ThemeData createAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: primaryColor).copyWith(
    primary: primaryColor,
    onPrimary: Colors.white,
    primaryContainer: appPrimaryTint,
    onPrimaryContainer: appNavy,
    secondary: appMuted,
    secondaryContainer: appSurfaceMuted,
    onSecondaryContainer: appText,
    tertiary: appWarning,
    tertiaryContainer: const Color(0xFFF7EEDC),
    onTertiaryContainer: const Color(0xFF684A21),
    surface: Colors.white,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: appSurfaceSubtle,
    surfaceContainer: appSurfaceMuted,
    surfaceContainerHigh: appSurfaceMuted,
    surfaceContainerHighest: appPrimaryTint,
    onSurface: appText,
    onSurfaceVariant: appMuted,
    outline: appMuted,
    outlineVariant: appBorder,
    error: appNegative,
    errorContainer: const Color(0xFFF9EBE8),
    onErrorContainer: const Color(0xFF79342E),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppearanceController.instance.fontFamily,
    visualDensity: AppearanceController.instance.compact
        ? VisualDensity.compact
        : VisualDensity.standard,
  );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  final surfaceShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(24),
    side: BorderSide(color: appBorder),
  );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: appBorder),
  );
  final type = base.textTheme.copyWith(
    displayLarge: base.textTheme.displayLarge?.copyWith(
      fontSize: AppType.displayLarge,
      fontWeight: FontWeight.w700,
      height: 1.1,
    ),
    displayMedium: base.textTheme.displayMedium?.copyWith(
      fontSize: AppType.displayMedium,
      fontWeight: FontWeight.w700,
      height: 1.1,
    ),
    displaySmall: base.textTheme.displaySmall?.copyWith(
      fontSize: AppType.display,
      fontWeight: FontWeight.w700,
      height: 1.15,
    ),
    headlineLarge: base.textTheme.headlineLarge?.copyWith(
      fontSize: AppType.hero,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    headlineMedium: base.textTheme.headlineMedium?.copyWith(
      fontSize: AppType.amount,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontSize: AppType.heading,
      fontWeight: FontWeight.w700,
      height: 1.25,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      fontSize: AppType.title,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -.25,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontSize: AppType.section,
      fontWeight: FontWeight.w700,
      height: 1.3,
      letterSpacing: 0,
    ),
    titleSmall: base.textTheme.titleSmall?.copyWith(
      fontSize: AppType.body,
      fontWeight: FontWeight.w600,
      height: 1.4,
      letterSpacing: 0,
    ),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(
      fontSize: AppType.body,
      height: 1.45,
      letterSpacing: 0,
    ),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(
      fontSize: AppType.body,
      height: 1.45,
      letterSpacing: 0,
    ),
    bodySmall: base.textTheme.bodySmall?.copyWith(
      fontSize: AppType.caption,
      color: appMuted,
      height: 1.45,
      letterSpacing: 0,
    ),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontSize: AppType.body,
      fontWeight: FontWeight.w600,
      height: 1.25,
      letterSpacing: 0,
    ),
    labelMedium: base.textTheme.labelMedium?.copyWith(
      fontSize: AppType.caption,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: 0,
    ),
    labelSmall: base.textTheme.labelSmall?.copyWith(
      fontSize: AppType.caption,
      fontWeight: FontWeight.w500,
      height: 1.3,
      letterSpacing: 0,
    ),
  );

  return base.copyWith(
    textTheme: type,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: AppPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.fuchsia: AppPageTransitionsBuilder(),
        TargetPlatform.windows: AppPageTransitionsBuilder(),
        TargetPlatform.linux: AppPageTransitionsBuilder(),
        TargetPlatform.macOS: AppPageTransitionsBuilder(),
      },
    ),

    scaffoldBackgroundColor: appBackground,
    appBarTheme: AppBarTheme(
      backgroundColor: appNavy,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: appText.withValues(alpha: .14),
      centerTitle: false,
      titleTextStyle: type.titleLarge?.copyWith(color: Colors.white),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: primaryColor,
      unselectedLabelColor: appMuted,
      indicatorColor: primaryColor,
      labelStyle: type.labelLarge,
      unselectedLabelStyle: type.labelLarge,
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: appNavy.withValues(alpha: .08),
      margin: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      clipBehavior: Clip.antiAlias,
      shape: surfaceShape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.md,
      ),
      border: inputBorder,
      enabledBorder: inputBorder,
      disabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: primaryColor, width: 1.6),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 1.6),
      ),
      labelStyle: TextStyle(color: appMuted),
      hintStyle: TextStyle(color: appMuted),
      helperStyle: TextStyle(fontSize: AppType.body, color: appMuted),
      errorStyle: const TextStyle(fontSize: AppType.body),
      helperMaxLines: 3,
      errorMaxLines: 3,
      prefixIconColor: appMuted,
      suffixIconColor: appMuted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.md,
        ),
        shape: controlShape,
        animationDuration: Duration(
          milliseconds: AppearanceController.instance.motion ? 120 : 0,
        ),
        textStyle: type.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        side: BorderSide(color: appBorder),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.md,
        ),
        shape: controlShape,
        animationDuration: Duration(
          milliseconds: AppearanceController.instance.motion ? 120 : 0,
        ),
        textStyle: type.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
        shape: controlShape,
        animationDuration: Duration(
          milliseconds: AppearanceController.instance.motion ? 120 : 0,
        ),
        textStyle: type.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.md,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: type.titleLarge,
      contentTextStyle: type.bodyMedium,
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        0,
        AppSpace.md,
        AppSpace.md,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: appNavy,
      surfaceTintColor: Colors.transparent,
      indicatorColor: appNavigationSelection,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : appNavigationText,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => type.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : appNavigationText,
        ),
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: appNavy,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: surfaceShape,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      side: BorderSide(color: appBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: appText,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: primaryColor,
      collapsedIconColor: appMuted,
    ),
    dataTableTheme: DataTableThemeData(
      headingTextStyle: type.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      dataTextStyle: type.bodyMedium,
      horizontalMargin: AppSpace.md,
      columnSpacing: AppSpace.lg,
      dataRowMinHeight: 56,
    ),
    dividerTheme: DividerThemeData(
      color: appBorder.withAlpha(180),
      thickness: 1,
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: type.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      subtitleTextStyle: type.bodySmall?.copyWith(color: appMuted),
      iconColor: primaryColor,
      textColor: appText,
      contentPadding: EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.micro,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primaryColor,
      linearTrackColor: scheme.primaryContainer,
    ),
  );
}
