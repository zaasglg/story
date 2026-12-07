import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/operations/work_screen.dart';

void main() {
  for (final own in [true, false]) {
    testWidgets(
      'shift display explains status and respects private projection: $own',
      (tester) async {
        tester.view.physicalSize = const Size(320, 932);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final path = own
            ? '/workers/me/work-days'
            : '/master/team/one/work-days';
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workDaysProvider(path).overrideWith(
                (ref) async => [
                  {
                    'work_date': '2026-10-10',
                    'object_name': 'ЖК Северный · корпус 2',
                    'hours': '8.00',
                    'm3': '10.00',
                    'status': own ? 'DRAFT' : 'APPROVED',
                    if (own) 'daily_earnings': '4500.00',
                    if (own) 'currency': 'RUB',
                  },
                ],
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ru'),
              supportedLocales: const [Locale('ru'), Locale('kk')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(body: WorkScreen(path: path)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('ЖК Северный · корпус 2'), findsOneWidget);
        expect(find.text('8 ч 0 мин'), findsOneWidget);
        expect(find.text('10 м³'), findsOneWidget);
        expect(
          find.text(own ? 'Не подтверждено' : 'Подтверждено'),
          findsOneWidget,
        );
        expect(find.text('DRAFT'), findsNothing);
        expect(find.text('APPROVED'), findsNothing);
        expect(
          find.text('Расчёт за смену'),
          own ? findsOneWidget : findsNothing,
        );
        if (own) {
          expect(find.text('4\u00a0500,00\u00a0₽'), findsOneWidget);
          expect(
            find.text('Предварительная сумма. Смена ещё не подтверждена.'),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
