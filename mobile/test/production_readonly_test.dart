import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/operations/production_screen.dart';
import 'package:m1917/features/operations/work_screen.dart';

void main() {
  testWidgets('worker sees daily results without entry controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/workers/me/work-days')
              .overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: ProductionScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WorkScreen), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Ввод объёма'), findsNothing);
    expect(find.textContaining('вносит администратор'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
