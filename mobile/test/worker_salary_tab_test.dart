import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/management_repository.dart';
import 'package:m1917/features/home/worker_salary_tab.dart';

void main() {
  testWidgets('employee salary shows month and preserves approval workflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider(
            '/admin/salary-ledger?worker_user_id=worker&limit=25&offset=0',
          ).overrideWith(
            (ref) async => [
              {
                'id': 'entry',
                'amount': '120000',
                'currency': 'RUB',
                'period': '2026-10-01',
                'status': 'APPROVED',
                'expected_revision': 3,
              },
            ],
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: WorkerSalaryTab(workerId: 'worker'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('2026'), findsOneWidget);
    await tester.tap(find.text('Запросить изменение'));
    await tester.pumpAndSettle();
    final form = tester.widget<AdminForm>(find.byType(AdminForm));
    expect(form.endpoint, '/admin/salary-ledger/entry/change-requests');
    expect(form.idempotent, isTrue);
    expect(form.fixedValues['expected_revision'], 3);
    expect(form.lockedFields, contains('expected_amount'));
    expect(tester.takeException(), isNull);
  });
}
