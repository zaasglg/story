import 'package:material_ui/material_ui.dart';

import 'design_tokens.dart';

const _actionBlue = Color(0xFF2554DD);
final _baselineTheme = ThemeData(
  useMaterial3: true,
  fontFamily: 'Manrope',
  fontFamilyFallback: const ['RobotoFlex'],
  colorScheme: ColorScheme.fromSeed(seedColor: _actionBlue).copyWith(
    error: ThemeData(useMaterial3: true).colorScheme.error,
    onError: ThemeData(useMaterial3: true).colorScheme.onError,
    errorContainer: ThemeData(useMaterial3: true).colorScheme.errorContainer,
    onErrorContainer: ThemeData(useMaterial3: true)
        .colorScheme
        .onErrorContainer,
    primary: _actionBlue,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFE4EBFF),
    onPrimaryContainer: _actionBlue,
    secondary: _actionBlue,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFE4EBFF),
    onSecondaryContainer: _actionBlue,
    tertiary: const Color(0xFF00885F),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFE4F8EE),
    onTertiaryContainer: const Color(0xFF2554DD),
  ),
);
final _materialTheme = _baselineTheme.copyWith(
  colorScheme: _baselineTheme.colorScheme.copyWith(
    surface: const Color(0xFFF1F4FA),
    surfaceDim: const Color(0xFFE6EBF3),
    surfaceBright: const Color(0xFFFFFFFF),
    surfaceContainerLowest: const Color(0xFFFFFFFF),
    surfaceContainerLow: const Color(0xFFFFFFFF),
    surfaceContainer: const Color(0xFFEBEFF7),
    surfaceContainerHigh: const Color(0xFFE0E7F4),
    surfaceContainerHighest: const Color(0xFFD2DCEF),
    onSurface: const Color(0xFF171D2A),
    onSurfaceVariant: const Color(0xFF59657B),
    outline: const Color(0xFF7B879D),
    outlineVariant: const Color(0xFFE1E7F0),
    surfaceTint: Colors.transparent,
  ),
  scaffoldBackgroundColor: const Color(0xFFF1F4FA),
  canvasColor: const Color(0xFFFFFFFF),
);

abstract final class AppColors {
  static const executiveHeader = Color(0xFF102A36);
  static const finance = Color(0xFFFFE582);
  static const notesAccent = Color(0xFF946400);
  static const financeInk = Color(0xFF20232B);
  static const operations = Color(0xFFDFE7FF);
  static const operationsInk = Color(0xFF234081);
  static const navigation = Color(0xFF20232B);
  static const onNavigation = Colors.white;
  static const navigationMuted = Color(0xFFB6BFCE);
  static const success = Color(0xFF00885F);
  static const successContainer = Color(0xFFE4F8EE);
  static ColorScheme get _scheme => _materialTheme.colorScheme;
  static Color get primary => _scheme.primary;
  static Color get onPrimary => _scheme.onPrimary;
  static Color get primaryContainer => _scheme.primaryContainer;
  static Color get onPrimaryContainer => _scheme.onPrimaryContainer;
  static Color get secondary => _scheme.secondary;
  static Color get secondaryContainer => _scheme.secondaryContainer;
  static Color get onSecondaryContainer => _scheme.onSecondaryContainer;
  static Color get tertiary => _scheme.tertiary;
  static Color get tertiaryContainer => _scheme.tertiaryContainer;
  static Color get onTertiaryContainer => _scheme.onTertiaryContainer;
  static Color get surface => _scheme.surface;
  static Color get surfaceContainerLow => _scheme.surfaceContainerLow;
  static Color get surfaceContainerHigh => _scheme.surfaceContainerHigh;
  static Color get onSurface => _scheme.onSurface;
  static Color get onSurfaceVariant => _scheme.onSurfaceVariant;
  static Color get outline => _scheme.outline;
  static Color get outlineVariant => _scheme.outlineVariant;
  static Color get error => _scheme.error;
  static Color get errorContainer => _scheme.errorContainer;
  static Color get onErrorContainer => _scheme.onErrorContainer;
  static Color get shadow => _scheme.shadow;
}

abstract final class AppTypography {
  static TextTheme apply(TextTheme base) => base.copyWith(
    headlineLarge: base.headlineLarge?.copyWith(
      fontSize: 34,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.5,
    ),
    headlineMedium: base.headlineMedium?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -.8,
    ),
    headlineSmall: base.headlineSmall?.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -.6,
    ),
    titleLarge: base.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      letterSpacing: -.5,
    ),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: base.bodyLarge?.copyWith(height: 1.5),
    bodyMedium: base.bodyMedium?.copyWith(height: 1.5),
    labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
}

ThemeData buildAppTheme({Brightness brightness = Brightness.light}) {
  final base = brightness == Brightness.light
      ? _materialTheme
      : ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          fontFamily: 'Manrope',
          fontFamilyFallback: const ['RobotoFlex'],
          colorScheme: ColorScheme.fromSeed(
            seedColor: _actionBlue,
            brightness: Brightness.dark,
          ),
        );
  final scheme = base.colorScheme;
  final text = AppTypography.apply(base.textTheme);
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
  );
  OutlineInputBorder fieldBorder(BorderSide side) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: side,
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 64,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: scheme.onSurface,
            foregroundColor: scheme.surfaceContainerLowest,
            minimumSize: const Size(
              AppSizes.touchTarget,
              AppSizes.buttonHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            shape: shape,
            textStyle: text.labelLarge,
            animationDuration: const Duration(milliseconds: 180),
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (states) => BorderSide(
                color: states.contains(WidgetState.focused)
                    ? scheme.onSurface
                    : Colors.transparent,
                width: 2,
              ),
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(AppSizes.touchTarget, AppSizes.buttonHeight),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        side: BorderSide(color: scheme.outlineVariant),
        shape: shape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(AppSizes.touchTarget, AppSizes.touchTarget),
        shape: shape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size.square(AppSizes.touchTarget),
        shape: shape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
      contentPadding: const EdgeInsets.all(AppSpacing.md),
      border: fieldBorder(BorderSide.none),
      enabledBorder: fieldBorder(BorderSide(color: scheme.outlineVariant)),
      focusedBorder: fieldBorder(BorderSide(color: scheme.primary, width: 1.5)),
      errorBorder: fieldBorder(BorderSide(color: scheme.error)),
      focusedErrorBorder: fieldBorder(
        BorderSide(color: scheme.error, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: AppSizes.navigationHeight,
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: shape,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall?.copyWith(
          fontSize: 11,
          letterSpacing: -.2,
          height: 1.2,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      horizontalTitleGap: AppSpacing.md,
      minLeadingWidth: AppSizes.touchTarget,
      iconColor: scheme.onSurfaceVariant,
      selectedColor: scheme.primary,
      selectedTileColor: scheme.primaryContainer,
      shape: shape,
      titleTextStyle: text.titleSmall?.copyWith(color: scheme.onSurface),
      subtitleTextStyle: text.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: scheme.shadow.withValues(alpha: .12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      menuPadding: const EdgeInsets.all(AppSpacing.sm),
      textStyle: text.bodyMedium?.copyWith(color: scheme.onSurface),
      labelTextStyle: WidgetStatePropertyAll(
        text.bodyMedium?.copyWith(color: scheme.onSurface),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(AppSpacing.sm)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.onSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      textStyle: text.bodySmall?.copyWith(color: scheme.surface),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainer,
      selectedColor: scheme.primaryContainer,
      side: BorderSide.none,
      shape: shape,
      labelStyle: text.labelMedium,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      showDragHandle: true,
      backgroundColor: scheme.surfaceContainerLow,
      modalBackgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
  );
}
