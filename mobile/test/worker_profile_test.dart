import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/worker_profile_content.dart';
import 'package:m1917/features/home/worker_salary_account.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

void main() {
  const profile = WorkerSummary(
    id: 'worker',
    fullName: 'Нұрлан Әбілов',
    phone: '+77000000004',
    employeeId: 'WORKER-001',
    city: 'Воронеж',
    brigadeName: 'Бригада №3',
    objectName: 'Бизнес-центр Центральный — второй строительный участок',
  );
  const account = {
    'bank_name': 'Kaspi bank',
    'iban': 'KZ86125KZT5004100100',
    'account_holder': 'Нұрлан Әбілов',
  };

  testWidgets('profile groups personal data, assignment and bank account', (
    tester,
  ) async {
    await mount(
      tester,
      PanelAdapter(),
      ProviderScope(
        overrides: [
          ownSalaryAccountProvider.overrideWith((ref) async => account),
        ],
        child: const WorkerProfileContent(profile: profile),
      ),
    );
    expect(find.text('Нұрлан Әбілов'), findsWidgets);
    expect(find.text('Личные данные'), findsOneWidget);
    expect(find.text('Место работы'), findsOneWidget);
    expect(find.byType(ClipOval), findsOneWidget);
    expect(find.text('+77000000004'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Показать'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Kaspi bank'), findsOneWidget);
    expect(find.text('KZ •••• 0100'), findsOneWidget);
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(find.text(account['iban']!), findsOneWidget);
    expect(find.text('Изменить'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'profile and revealed IBAN fit narrow phone at large text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        PanelAdapter(),
        ProviderScope(
          overrides: [
            ownSalaryAccountProvider.overrideWith((ref) async => account),
          ],
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 900),
              textScaler: TextScaler.linear(1.6),
            ),
            child: WorkerProfileContent(profile: profile),
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Показать'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать'));
      await tester.pumpAndSettle();
      expect(find.text(account['iban']!), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'missing profile assignments remain readable without invented values',
    (tester) async {
      await mount(
        tester,
        PanelAdapter(),
        ProviderScope(
          overrides: [
            ownSalaryAccountProvider.overrideWith((ref) async => null),
          ],
          child: const WorkerProfileContent(
            profile: WorkerSummary(
              id: 'one',
              fullName: 'Асан',
              city: null,
              brigadeName: null,
            ),
          ),
        ),
      );
      expect(find.text('Не указано'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Реквизиты не добавлены'), 200);
      expect(find.text('Реквизиты добавляет руководитель.'), findsOneWidget);
      expect(find.text('Копировать'), findsNothing);
    },
  );
}
