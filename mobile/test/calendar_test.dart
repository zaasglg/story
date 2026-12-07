import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/operations/calendar_screen.dart';
import 'package:m1917/features/operations/work_screen.dart';

void main() {
  testWidgets('calendar shows only shifts for the selected day', (
    tester,
  ) async {
    final today = DateTime.now();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/workers/me/schedules').overrideWith(
            (ref) async => [
              {
                'work_date': date,
                'worker_name': 'Worker',
                'object_name': 'Today object',
                'brigade_name': 'Team',
                'shift_start': '08:00',
                'shift_end': '17:00',
              },
              {
                'work_date': '2001-01-01',
                'worker_name': 'Worker',
                'object_name': 'Old object',
                'brigade_name': 'Team',
                'shift_start': '08:00',
                'shift_end': '17:00',
              },
            ],
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: ScheduleCalendar(path: '/workers/me/schedules')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Today object'), findsOneWidget);
    expect(find.text('Old object'), findsNothing);
  });
  Future<void> calendar(
    WidgetTester tester, {
    DateTime? initial,
    bool large = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/workers/me/schedules').overrideWith(
            (ref) async => [
              {
                'work_date': '2024-02-29',
                'worker_name': 'Нұрлан Әбілов',
                'object_name': 'ЖК Северный',
                'brigade_name': 'Бригада №1',
                'shift_start': '08:00:00',
                'shift_end': '19:00:00',
              },
              {
                'work_date': '2024-03-01',
                'worker_name': 'Асан',
                'object_name': 'Другой объект',
                'brigade_name': 'Бригада №2',
                'shift_start': '09:00',
                'shift_end': '18:00',
              },
            ],
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 900),
                textScaler: TextScaler.linear(large ? 1.6 : 1),
              ),
              child: ScheduleCalendar(
                path: '/workers/me/schedules',
                initialDate: initial ?? DateTime(2024, 2, 28),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('calendar marks scheduled days and selects a leap day', (
    tester,
  ) async {
    await calendar(tester);
    expect(find.byKey(const ValueKey('shift-dot-2024-02-29')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-day-2024-02-30')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('calendar-day-2024-02-29')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('ЖК Северный'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('08:00 — 19:00'), findsOneWidget);
    expect(find.text('Другой объект'), findsNothing);
  });

  testWidgets(
    'month navigation clamps dates and Today restores the current month',
    (tester) async {
      await calendar(tester, initial: DateTime(2024, 3, 31));
      await tester.tap(find.byTooltip('Предыдущий месяц'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('calendar-day-2024-02-29')),
        findsOneWidget,
      );
      expect(find.text('ЖК Северный'), findsOneWidget);
      await tester.tap(find.text('Сегодня'));
      await tester.pumpAndSettle();
      final now = DateTime.now();
      expect(
        find.byKey(
          ValueKey(
            'calendar-day-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'calendar fits narrow phones with large text and exposes empty days',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await calendar(tester, large: true);
      await tester.scrollUntilVisible(
        find.text('На этот день смен нет'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('На этот день смен нет'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
