import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/widgets/finance_summary.dart';
import 'package:m1917/features/operations/finance_screen.dart';
import 'package:m1917/features/operations/work_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Map<String, dynamic> payroll({
  String currency = 'RUB',
  String remaining = '20710.00',
}) => {
  'currency': currency,
  'salary': '24300.00',
  'bonus': '0.00',
  'deduction': '125.00',
  'penalty': '0.00',
  'advance': '3590.00',
  'payment': '0.00',
  'monthly_pay': '24300.00',
  'remaining': remaining,
};

Widget app(Widget child) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru'), Locale('kk')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('worker sees payable total first and advance is counted once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final period = '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/workers/me/finance?period=$period')
              .overrideWith((ref) async => [payroll()]),
          workDaysProvider('/workers/me/finance/history?period=$period')
              .overrideWith(
                (ref) async => [
                  {
                    'id': 'entry',
                    'type': 'SALARY',
                    'amount': '40000.00',
                    'currency': 'KZT',
                    'period': period,
                    'reason': 'Зарплата за месяц',
                    'created_at': '2026-10-15T10:00:00',
                    'corrected': true,
                  },
                ],
              ),
        ],
        child: app(const OwnFinanceScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Осталось выплатить'), findsOneWidget);
    expect(find.text('20\u00a0710,00\u00a0₽'), findsOneWidget);
    expect(find.text('3\u00a0590,00\u00a0₽'), findsNWidgets(2));
    expect(find.text('Зарплата'), findsOneWidget);
    expect(find.text('Надбавка'), findsOneWidget);
    expect(find.text('Удержание'), findsOneWidget);
    expect(find.text('125,00\u00a0₽'), findsOneWidget);
    expect(find.text('Штраф'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Осталось выплатить')).dy,
      lessThan(tester.getTopLeft(find.text('Начислено за месяц')).dy),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('finance_history_Зарплата')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('finance_history_filter')),
      findsOneWidget,
    );
    expect(find.text('Зарплата'), findsNWidgets(2));
    expect(find.text('Зарплата за месяц'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(find.text('+ 40 000,00 ₸'), findsOneWidget);
    expect(find.text('15.10.2026, 10:00'), findsOneWidget);
    expect(find.text('Зарплата за месяц'), findsOneWidget);
    expect(find.text('Сумма скорректирована'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'negative payroll balance stays negative and currencies stay separate',
    (tester) async {
      await tester.pumpWidget(
        app(
          ListView(
            children: [
              PayrollSummary(row: payroll(remaining: '-100.00')),
              PayrollSummary(row: payroll(currency: 'KZT')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Отрицательный баланс'), findsOneWidget);
      expect(find.text('-100,00\u00a0₽'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('20\u00a0710,00\u00a0₸'), 250);
      expect(find.text('20\u00a0710,00\u00a0₸'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'company loss is labelled as loss with an accounting explanation',
    (tester) async {
      await tester.pumpWidget(
        app(
          CompanyFinanceSummary(
            row: const {
              'currency': 'RUB',
              'approved_revenue': '100',
              'approved_expenses': '150',
              'net_profit': '-50',
            },
          ),
        ),
      );
      expect(find.text('Убыток'), findsOneWidget);
      expect(find.text('50,00\u00a0₽'), findsOneWidget);
      expect(
        find.text(
          'Зарплатные начисления не включаются в расходы автоматически.',
        ),
        findsOneWidget,
      );
    },
  );
}
