import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/home/worker_dashboard.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';

void main() {
  for (final working in [true, false]) {
    testWidgets(
      'dashboard shows recorded shift and routes the real action: $working',
      (tester) async {
        tester.view.physicalSize = const Size(320, 932);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var workOpened = 0;
        var calendarOpened = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ownProfileProvider.overrideWith(
                (ref) async => const WorkerSummary(
                  id: 'one',
                  fullName: 'Асан Оразғали',
                  city: 'Lipetsk',
                  brigadeName: 'Бригада №1',
                ),
              ),
              workerDashboardProvider.overrideWith(
                (ref) async => {
                  'server_time': '2026-10-30T08:47:00+03:00',
                  'utc_offset_minutes': 180,
                  'work_date': '2026-10-30',
                  'state': working ? 'WORKING' : 'NONE',
                  'check_in': working ? '2026-10-30T05:47:00Z' : null,
                  'hours': working ? '7.216667' : '0',
                  'm3': working ? '12.5' : '0',
                  'planned_hours': working ? '8' : null,
                },
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ru'),
              supportedLocales: const [Locale('ru'), Locale('kk')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: WorkerDashboard(
                  onWork: () => workOpened++,
                  onCalendar: () => calendarOpened++,
                  onPass: () {},
                  onChat: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Асан Оразғали'), findsOneWidget);
        expect(find.text('08:47'), findsOneWidget);
        expect(
          find.text(working ? 'Смена идёт' : 'Смена на сегодня не назначена'),
          findsOneWidget,
        );
        expect(
          find.text(working ? 'Приход отмечен' : 'Текущее время'),
          findsOneWidget,
        );
        if (working) {
          expect(find.text('12,5'), findsOneWidget);
          expect(find.text('7:13'), findsOneWidget);
        }
        final action = find.text(
          working ? 'Посмотреть смену' : 'Открыть расписание',
        );
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        await tester.tap(action);
        expect(workOpened, working ? 1 : 0);
        expect(calendarOpened, working ? 0 : 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
