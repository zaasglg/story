import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_expenses_screen.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/management_repository.dart';

void main() {
  testWidgets('admin expenses show categories and open expense creation only', (
    tester,
  ) async {
    final now = DateTime.now();
    final from = '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
    final to = DateTime(
      now.year,
      now.month + 1,
      0,
    ).toIso8601String().substring(0, 10);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider(
            '/admin/expenses-summary?date_from=$from&date_to=$to',
          ).overrideWith(
            (ref) async => [
              {
                'category': 'material',
                'currency': 'RUB',
                'total': '450.00',
                'count': 1,
              },
            ],
          ),
          managementListProvider('/admin/cities')
              .overrideWith((ref) async => []),
          managementListProvider('/admin/objects')
              .overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: AdminExpensesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Доходы'), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const Key('admin_add_expense')),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('admin_add_expense')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AdminForm>(find.byType(AdminForm)).endpoint,
      '/admin/expenses',
    );
    expect(tester.takeException(), isNull);
  });
}
