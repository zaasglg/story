import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/admin_resources.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

void main() {
  testWidgets(
    'schedule shows employee, date, times and object before opening details',
    (tester) async {
      final adapter = PanelAdapter();
      adapter.records['/admin/schedules'] = [
        {
          'id': 'shift',
          'worker_user_id': 'worker',
          'brigade_id': 'brigade',
          'object_id': 'object',
          'work_date': '2026-11-05',
          'shift_start': '08:00:00',
          'shift_end': '18:00:00',
          'approved': true,
          'is_working_day': true,
        },
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(resource: adminResources['/admin/schedules']!),
      );
      expect(find.textContaining('08:00 — 18:00'), findsOneWidget);
      expect(find.textContaining('Объект №1'), findsWidgets);
      expect(find.text('Запланировано'), findsOneWidget);
      expect(find.text('Назначить смену'), findsOneWidget);
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Запланированная смена'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
