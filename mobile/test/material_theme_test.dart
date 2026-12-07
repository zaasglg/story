import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/design_tokens.dart';
import 'package:m1917/app/theme.dart';

void main() {
  test(
    'surfaces separate content from the canvas with accessible controls',
    () {
      final theme = buildAppTheme();
      final scheme = theme.colorScheme;
      expect(scheme.surface, isNot(scheme.surfaceContainerLow));
      expect(scheme.surfaceContainerHigh, isNot(scheme.surfaceContainerLow));
      expect(scheme.surfaceTint, Colors.transparent);
      expect(theme.scaffoldBackgroundColor, scheme.surface);
      expect(theme.cardTheme.color, scheme.surfaceContainerLow);
      expect(theme.inputDecorationTheme.fillColor, scheme.surfaceContainerLow);
      expect(theme.inputDecorationTheme.filled, isTrue);
      expect(
        theme.inputDecorationTheme.focusedBorder?.borderSide.color,
        scheme.primary,
      );
      expect(
        theme.inputDecorationTheme.errorBorder?.borderSide.color,
        scheme.error,
      );
      expect(
        theme.filledButtonTheme.style?.minimumSize?.resolve({})?.height,
        greaterThanOrEqualTo(AppSizes.touchTarget),
      );
      expect(theme.navigationBarTheme.indicatorColor, scheme.primaryContainer);
      expect(AppColors.primary, const Color(0xFF2554DD));
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Manrope');
    },
  );

  test('shared theme components also use dark color roles', () {
    final theme = buildAppTheme(brightness: Brightness.dark);
    expect(theme.brightness, Brightness.dark);
    expect(theme.cardTheme.color, theme.colorScheme.surfaceContainerLow);
    expect(
      theme.inputDecorationTheme.fillColor,
      theme.colorScheme.surfaceContainerLow,
    );
    expect(
      theme.navigationBarTheme.backgroundColor,
      theme.colorScheme.surfaceContainerLow,
    );
  });
}
