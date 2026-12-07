import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/management_repository.dart';
import 'package:m1917/features/home/worker_equipment_tab.dart';

void main() {
  testWidgets('admin issues inventory to the selected employee', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider('/admin/equipment/issues')
              .overrideWith((ref) async => []),
          managementListProvider('/admin/equipment')
              .overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: WorkerEquipmentTab(workerId: 'worker', canManage: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('worker_issue_equipment')));
    await tester.pumpAndSettle();
    final form = tester.widget<AdminForm>(find.byType(AdminForm));
    expect(form.endpoint, '/admin/equipment/issues');
    expect(form.fixedValues, {'worker_user_id': 'worker'});
    expect(form.fields.any((field) => field.key == 'worker_user_id'), isFalse);
    expect(form.fields.any((field) => field.key == 'quantity'), isTrue);
    expect(tester.takeException(), isNull);
  });
}
