import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/admin_resources.dart';
import 'package:m1917/features/home/admin_form.dart';

import 'admin_panel_test.dart' as panel;

void main() {
  testWidgets('payment category filters server query and prefills creation', (
    tester,
  ) async {
    final adapter = panel.PanelAdapter();
    await panel.mount(
      tester,
      adapter,
      AdminResourceScreen(
        resource: adminResources['/admin/financial-requests']!,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('payment_tab_PENALTY')));
    await tester.pumpAndSettle();
    expect(adapter.catalogReads.last.uri.queryParameters['type'], 'PENALTY');
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AdminForm>(find.byType(AdminForm)).initial['type'],
      'PENALTY',
    );
    expect(tester.takeException(), isNull);
  });
}
