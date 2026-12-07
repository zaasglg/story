import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/localization/date_time_format.dart';
import 'package:m1917/core/localization/translations.dart';
import 'package:m1917/core/localization/work_duration.dart';
import 'package:m1917/features/operations/attendance_summary.dart';
import 'package:m1917/features/operations/shift_scan_result_card.dart';

void main() {
  test(
    'whole minutes override rounded hours and object wall clock is retained',
    () {
      expect(workDuration('10.27', minutes: 616), '10 ч 16 мин');
      expect(workDuration('10.27', minutes: 615), '10 ч 15 мин');
      expect(workDuration('1.5'), '1 ч 30 мин');
      expect(workDuration(null), '0 ч 0 мин');
      expect(workDuration('NaN', minutes: -1), '0 ч 0 мин');
      expect(
        translate(workDuration('10.27', minutes: 616), 'kk'),
        '10 сағ 16 мин',
      );
      expect(
        translate('Ушёл • 10 ч 16 мин', 'kk'),
        'Жұмыстан шықты • 10 сағ 16 мин',
      );
      expect(
        formatObjectDateTime('2026-09-24T08:47:00+03:00'),
        '24.09.2026, 08:47',
      );
    },
  );

  testWidgets(
    'summary uses totals from the server rather than the loaded page',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AttendanceSummary(
                data: {
                  'total': 12,
                  'scheduled': 12,
                  'arrived': 11,
                  'hours': '81.47',
                  'worked_minutes': 4888,
                  'counts': {
                    'WORKING': 3,
                    'FINISHED': 8,
                    'ABSENT': 1,
                    'NOT_ARRIVED': 0,
                  },
                  'items': [
                    {'worker_name': 'Один загруженный работник'},
                  ],
                },
              ),
            ),
          ),
        ),
      );
      for (final metric in {
        'По расписанию': '12',
        'Пришли': '11',
        'Завершили работу': '8',
        'Отсутствуют': '1',
      }.entries) {
        final card = find
            .ancestor(of: find.text(metric.key), matching: find.byType(Card))
            .first;
        expect(
          find.descendant(of: card, matching: find.text(metric.value)),
          findsOneWidget,
        );
      }
      expect(find.text('81 ч 28 мин'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'scan results fit a scaled narrow phone and translate to Kazakh',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          locale: const Locale('kk'),
          supportedLocales: const [Locale('kk')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ShiftScanResultCard(
                data: {
                  'state': 'FINISHED',
                  'full_name': 'Оразғали Асан',
                  'employee_id': 'EMP-017',
                  'object_name': 'Липецк №1',
                  'actor_name': 'Ерлан Сейітов',
                  'check_in': '2026-09-24T08:47:00+03:00',
                  'check_out': '2026-09-24T19:03:00+03:00',
                  'hours': '10.27',
                  'worked_minutes': 616,
                },
              ),
            ),
          ),
        ),
      );
      expect(find.text('Жұмыстан шықты'), findsOneWidget);
      expect(find.text('10 сағ 16 мин'), findsOneWidget);
      expect(find.text('Липецк №1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
