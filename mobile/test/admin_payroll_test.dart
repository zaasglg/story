import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_payroll_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

void main() {
  test('payroll money preserves fractional amounts and negative balances', () {
    expect(payrollMinor('120000.50'), 12000050);
    expect(payrollMinor('-12.75'), -1275);
    expect(payrollMinor(null), 0);
  });

  testWidgets('payroll totals include advances and never mix currencies', (
    tester,
  ) async {
    final now = DateTime.now();
    final path =
        '/admin/payroll?period=${now.year}-${now.month.toString().padLeft(2, '0')}-01';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider('/admin/workers').overrideWith(
            (ref) async => [
              {'id': 'one', 'full_name': 'Асан', 'city': 'Курск'},
              {'id': 'two', 'full_name': 'Ерлан'},
            ],
          ),
          managementListProvider(path).overrideWith(
            (ref) async => [
              {
                'worker_user_id': 'one',
                'currency': 'RUB',
                'monthly_pay': '100.50',
                'advance': '10',
                'payment': '20',
                'remaining': '70.50',
              },
              {
                'worker_user_id': 'one',
                'currency': 'KZT',
                'monthly_pay': '900000',
                'advance': '0',
                'payment': '0',
                'remaining': '900000',
              },
            ],
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: AdminPayrollScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(payrollMoney(10050, 'RUB')), findsOneWidget);
    expect(find.text(payrollMoney(3000, 'RUB')), findsOneWidget);
    expect(find.text(payrollMoney(7050, 'RUB')), findsOneWidget);
    final listScroll = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('К выплате').first,
      150,
      scrollable: listScroll,
    );
    await tester.tap(find.text('К выплате').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('payroll_worker_one')),
      150,
      scrollable: listScroll,
    );
    expect(find.byKey(const ValueKey('payroll_worker_two')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
