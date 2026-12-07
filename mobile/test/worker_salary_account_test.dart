import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/worker_salary_account.dart';

void main() {
  const account = {
    'bank_name': 'Halyk',
    'iban': 'KZ86125KZT5004100100',
    'account_holder': 'Оразғали Асан',
  };
  Future<void> mount(
    WidgetTester tester, {
    required bool canEdit,
    bool own = false,
    Map<String, dynamic>? data = account,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          salaryAccountProvider('worker').overrideWith((ref) async => data),
          ownSalaryAccountProvider.overrideWith((ref) async => data),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: own
                  ? const WorkerSalaryAccount.own()
                  : WorkerSalaryAccount(
                      workerId: 'worker',
                      workerName: 'Оразғали Асан',
                      canEdit: canEdit,
                    ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('read-only account can be revealed without editing controls', (tester) async {
    await mount(tester, canEdit: false);
    expect(find.text('Halyk'), findsOneWidget);
    expect(find.text('KZ •••• 0100'), findsOneWidget);
    expect(find.text(account['iban']!), findsNothing);
    expect(find.text('Изменить'), findsNothing);
    expect(find.text('Удалить'), findsNothing);
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(find.text(account['iban']!), findsOneWidget);
    await tester.tap(find.text('Скрыть'));
    await tester.pumpAndSettle();
    expect(find.text(account['iban']!), findsNothing);
  });
  testWidgets('boss can open bank form with current data', (tester) async {
    await mount(tester, canEdit: true);
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Halyk'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, account['iban']!),
      findsOneWidget,
    );
    expect(find.text('Сохранить'), findsOneWidget);
  });
  testWidgets('missing account offers add action only to authorized editor', (
    tester,
  ) async {
    await mount(tester, canEdit: false, data: null);
    expect(find.text('Реквизиты не добавлены'), findsOneWidget);
    expect(find.text('Добавить счёт'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await mount(tester, canEdit: true, data: null);
    expect(find.text('Добавить счёт'), findsOneWidget);
  });
  testWidgets('worker sees own masked account without editing controls', (
    tester,
  ) async {
    await mount(tester, canEdit: false, own: true);
    expect(find.text('Мой зарплатный счёт'), findsOneWidget);
    expect(find.text('Halyk'), findsOneWidget);
    expect(find.text('KZ •••• 0100'), findsOneWidget);
    expect(find.text('Оразғали Асан'), findsOneWidget);
    expect(find.text('Изменить'), findsNothing);
    expect(find.text('Удалить'), findsNothing);
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(find.text(account['iban']!), findsOneWidget);
  });

  testWidgets('worker is told who adds missing bank details', (tester) async {
    await mount(tester, canEdit: false, own: true, data: null);
    expect(find.text('Реквизиты не добавлены'), findsOneWidget);
    expect(find.text('Реквизиты добавляет руководитель.'), findsOneWidget);
    expect(find.text('Добавить счёт'), findsNothing);
  });
}
