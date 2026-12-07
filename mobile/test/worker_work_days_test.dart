import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/management_repository.dart';
import 'package:m1917/features/home/worker_work_days_tab.dart';

void main() {
  testWidgets('daily results are scoped to the employee for read and create', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider('/admin/work-days').overrideWith(
            (ref) async => [
              {
                'id': 'day',
                'worker_user_id': 'worker',
                'hours': '8',
                'm3': '0',
                'work_date': '2026-11-06',
                'object_name': 'Склад',
                'status': 'DRAFT',
              },
              {
                'id': 'other',
                'worker_user_id': 'other',
                'hours': '4',
                'm3': '0',
                'work_date': '2026-11-06',
                'object_name': 'Чужой объект',
              },
            ],
          ),
          managementListProvider('/admin/objects')
              .overrideWith((ref) async => []),
          managementListProvider('/admin/brigades')
              .overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: WorkerWorkDaysTab(worker: {'id': 'worker'}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('worker_work_day_day')), findsOneWidget);
    expect(find.byKey(const ValueKey('worker_work_day_other')), findsNothing);
    await tester.tap(find.byKey(const Key('worker_add_work_day')));
    await tester.pumpAndSettle();
    final form = tester.widget<AdminForm>(find.byType(AdminForm));
    expect(form.fixedValues, {'worker_user_id': 'worker'});
    expect(form.fields.any((field) => field.key == 'worker_user_id'), isFalse);
    expect(
      form.fields.firstWhere((field) => field.key == 'hours').required,
      isFalse,
    );
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('worker_work_day_day')));
    await tester.pumpAndSettle();
    final edit = tester.widget<AdminForm>(find.byType(AdminForm));
    expect(edit.endpoint, '/admin/work-days/day');
    expect(edit.method, 'PATCH');
  });
}
