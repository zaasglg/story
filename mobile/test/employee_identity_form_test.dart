import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/admin_resources.dart';

import 'admin_panel_test.dart' as panel;

void main() {
  test('create and edit forms expose identity details and no manual employee number', () {
    final resource = adminResources['/admin/workers']!;
    for (final fields in [resource.fields, resource.editFields!]) {
      final keys = fields.map((field) => field.key).toSet();
      expect(
        keys,
        containsAll([
          'birth_date',
          'birth_place',
          'gender',
          'iin',
          'citizenship',
          'identity_document_type',
          'document_series',
          'passport_number',
          'document_issued_by',
          'document_issue_date',
          'document_expiry_date',
          'registration_address',
        ]),
      );
      expect(keys, isNot(contains('employee_id')));
    }
  });

  testWidgets(
    'birth date supports years before 2000 and IIN rejects non-digits',
    (tester) async {
      final resource = adminResources['/admin/workers']!;
      await panel.mount(
        tester,
        panel.PanelAdapter(),
        AdminForm(
          title: 'Личные данные',
          fields: resource.fields
              .where((field) => ['birth_date', 'iin'].contains(field.key))
              .toList(),
          endpoint: '/admin/workers',
          initial: const {'birth_date': '1985-06-12'},
        ),
      );
      await tester.tap(find.widgetWithText(TextFormField, 'Дата рождения'));
      await tester.pumpAndSettle();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.firstDate.year, 1900);
      expect(dialog.initialDate!.year, 1985);
      Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'ИИН'),
        'ABCDEFGHIJKL',
      );
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(find.text('ИИН должен содержать 12 цифр'), findsOneWidget);
    },
  );
}
