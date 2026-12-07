import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/management_repository.dart';
import 'package:m1917/features/home/object_work_progress_tab.dart';
import 'package:m1917/core/widgets/employee_photo.dart';

void main() {
  for (final canComplete in [false, true]) {
    testWidgets(
      'object progress shows per-person results and completion access: $canComplete',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              managementRecordProvider(
                '/objects/one/work-progress?limit=25&offset=0',
              ).overrideWith(
                (ref) async => {
                  'status': 'ACTIVE',
                  'total': 1,
                  'hours': '8',
                  'm3': '2.5',
                  'planned_volume_m3': '5',
                  'remaining_m3': '2.5',
                  'items': [
                    {
                      'worker_name': 'Асан Оразғали',
                      'photo_url': null,
                      'brigade_name': 'Бригада №1',
                      'work_date': '2026-11-06',
                      'hours': '8',
                      'm3': '2.5',
                      'status': 'APPROVED',
                    },
                  ],
                },
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(),
              home: Scaffold(
                body: ObjectWorkProgressTab(
                  objectId: 'one',
                  canComplete: canComplete,
                  onChanged: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Выполнено: 2.5 м³'), findsOneWidget);
        expect(find.text('Осталось: 2.5 м³'), findsOneWidget);
        expect(find.text('Выполнено 50%'), findsOneWidget);
        expect(
          find.text('Завершить объект'),
          canComplete ? findsOneWidget : findsNothing,
        );
        await tester.scrollUntilVisible(find.text('Асан Оразғали'), 200);
        expect(find.byType(EmployeePhoto), findsOneWidget);
        expect(find.textContaining('Подтверждено'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
