import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_home_overview.dart';
import 'package:m1917/features/home/management_repository.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

void main() {
  testWidgets('recent action identifies actor, subject and changed value', (
    tester,
  ) async {
    await mount(
      tester,
      PanelAdapter(),
      ProviderScope(
        overrides: [
          managementRecordProvider.overrideWith(
            (ref, path) async => <String, dynamic>{},
          ),
          managementListProvider.overrideWith(
            (ref, path) async => path == AdminHomeOverview.auditPath
                ? [
                    <String, dynamic>{
                      'action': 'WORKER_UPDATED',
                      'actor_name': 'Айбек',
                      'subject_name': 'Марат',
                      'succeeded': true,
                      'created_at': '2026-11-05T10:00:00Z',
                      'changes': [
                        {
                          'field': 'status',
                          'before': 'ACTIVE',
                          'after': 'BLOCKED',
                        },
                      ],
                    },
                  ]
                : <Map<String, dynamic>>[],
          ),
        ],
        child: AdminHomeOverview(onOpen: (_) {}),
      ),
    );
    await tester.scrollUntilVisible(
      find.textContaining('Айбек'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Марат'), findsOneWidget);
    expect(find.textContaining('→'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'admin overview uses report values and opens the selected section',
    (tester) async {
      final opened = <String>[];
      await mount(
        tester,
        PanelAdapter(),
        ProviderScope(
          overrides: [
            managementRecordProvider.overrideWith(
              (ref, path) async => {
                'date_to': '2026-11-05',
                'active_workers': 12,
                'active_objects': 3,
                'today': {'working': 8, 'excused': 2, 'absent': 1},
              },
            ),
            managementListProvider.overrideWith(
              (ref, path) async => path == '/admin/brigades'
                  ? List.generate(4, (i) => {'id': '$i'})
                  : <Map<String, dynamic>>[],
            ),
          ],
          child: AdminHomeOverview(onOpen: opened.add),
        ),
      );
      for (final count in ['12', '3', '8', '2', '1', '4']) {
        expect(find.text(count), findsOneWidget);
      }
      await tester.tap(find.text('Объекты'));
      await tester.pumpAndSettle();
      expect(opened, ['/admin/objects']);
      expect(find.text('Последние действия'), findsOneWidget);
      expect(find.text('Записей пока нет'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
