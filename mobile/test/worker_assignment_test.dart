import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/management_repository.dart';
import 'package:m1917/features/home/worker_assignment_tab.dart';

void main() {
  Map<String, dynamic>? changedWorker;
  Future<void> mount(WidgetTester tester, {bool assigned = true}) async {
    changedWorker = null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementRecordProvider('/admin/catalog/workers/worker')
              .overrideWith(
                (ref) async => {
                  'item': {
                    'id': 'worker',
                    'city': 'Курск',
                    'assignment': assigned
                        ? {
                            'brigade_id': 'brigade',
                            'brigade_name': 'Бригада №2',
                            'object_name': 'Склад',
                            'object_id': 'object',
                            'master_user_id': 'master',
                            'effective_from': '2026-11-05T10:00:00Z',
                          }
                        : null,
                  },
                },
              ),
          managementListProvider('/admin/masters').overrideWith(
            (ref) async => [
              {'id': 'master', 'full_name': 'Ерлан'},
            ],
          ),
          managementListProvider('/admin/brigades').overrideWith(
            (ref) async => [
              {'id': 'brigade', 'name': 'Бригада №2'},
            ],
          ),
          managementListProvider('/admin/objects').overrideWith(
            (ref) async => [
              {'id': 'object', 'name': 'Склад'},
            ],
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkerAssignmentTab(
                workerId: 'worker',
                onChanged: (worker) => changedWorker = worker,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('assignment shows context and edits only this worker', (
    tester,
  ) async {
    await mount(tester);
    expect(find.text('Ерлан'), findsOneWidget);
    expect(find.text('Склад'), findsOneWidget);
    expect(find.text('Бригада №2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('worker_assignment_edit')));
    await tester.pumpAndSettle();
    final form = tester.widget<AdminForm>(find.byType(AdminForm));
    expect(form.endpoint, '/admin/workers/worker/assignment');
    expect(form.initial['brigade_id'], 'brigade');
    expect(form.fields.any((field) => field.key == 'worker_user_id'), isFalse);
    Navigator.of(tester.element(find.byType(AdminForm))).pop(true);
    await tester.pumpAndSettle();
    expect(changedWorker?['id'], 'worker');
    expect(changedWorker?['assignment']['brigade_name'], 'Бригада №2');
    expect(find.text('Ерлан'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unassigned employee can be assigned and cannot be unassigned', (
    tester,
  ) async {
    await mount(tester, assigned: false);
    expect(find.text('Назначить сотрудника'), findsOneWidget);
    expect(find.byKey(const Key('worker_assignment_end')), findsNothing);
  });
}
