import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/admin_resources.dart';

import 'admin_panel_test.dart' as panel;

void main() {
  testWidgets('new form fields initialize without losing an existing draft', (
    tester,
  ) async {
    final fields = ValueNotifier<List<AdminField>>(const [
      AdminField('name', 'Название'),
    ]);
    addTearDown(fields.dispose);
    await panel.mount(
      tester,
      panel.PanelAdapter(),
      ValueListenableBuilder<List<AdminField>>(
        valueListenable: fields,
        builder: (context, value, child) => AdminForm(
          key: const ValueKey('changing_form'),
          title: 'Форма',
          fields: value,
          endpoint: '/admin/equipment',
          method: 'POST',
          initial: const {},
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Название *'),
      'Черновик',
    );
    fields.value = const [
      AdminField('name', 'Название'),
      AdminField(
        'effective_to',
        'Действует до',
        kind: AdminFieldKind.date,
        required: false,
      ),
      AdminField('price', 'Цена', kind: AdminFieldKind.number, required: false),
    ];
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Черновик'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Действует до'), findsOneWidget);
      // Exercise the lifecycle hook without the test binding waiting for a new frame.
      // ignore: invalid_use_of_protected_member
      tester.state<State>(find.byType(AdminForm)).reassemble();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Черновик'), findsOneWidget);
  });
}
