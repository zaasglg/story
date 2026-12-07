import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/object_calendar_summary.dart';

void main() {
  testWidgets('calendar example makes date, closure and reason explicit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: ObjectCalendarSummary(
            record: {
              'work_date': '2026-11-13',
              'is_working_day': false,
              'reason': 'Демо: технический перерыв',
            },
          ),
        ),
      ),
    );
    expect(find.text('13.11.2026'), findsOneWidget);
    expect(find.text('Выходной · объект закрыт'), findsOneWidget);
    expect(find.text('Демо: технический перерыв'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
