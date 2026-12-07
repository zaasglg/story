import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/boss_resources.dart';
import 'package:m1917/features/home/private_bank_details.dart';

import 'admin_panel_test.dart' show mount;
import 'boss_panel_test.dart' show BossAdapter;

void main() {
  const account = {
    'id': 'private',
    'name': 'Личный счёт',
    'bank_name': 'Halyk',
    'iban': 'KZ86125KZT5004100100',
    'account_holder': 'Оразғали Асан',
  };
  testWidgets('private details mask IBAN and allow explicit reveal and copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(24),
            child: PrivateBankDetails(account: account),
          ),
        ),
      ),
    );
    expect(find.text('KZ •••• 0100'), findsOneWidget);
    expect(find.text(account['iban']!), findsNothing);
    await tester.tap(find.text('Показать'));
    await tester.pump();
    expect(find.text(account['iban']!), findsOneWidget);
    await tester.tap(find.text('Скрыть'));
    await tester.pump();
    expect(find.text(account['iban']!), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.text('Копировать'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpAndSettle();
    expect(find.text('IBAN скопирован'), findsOneWidget);
  });
  testWidgets(
    'personal account list stays masked and opens protected details',
    (tester) async {
      final adapter = BossAdapter();
      adapter.records['/boss/personal-bank-accounts'] = [account];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(
          resource: bossResources['/boss/personal-bank-accounts']!,
        ),
      );
      expect(find.text(account['iban']!), findsNothing);
      expect(find.text('Halyk · KZ •••• 0100'), findsOneWidget);
      await tester.tap(find.text('Личный счёт'));
      await tester.pumpAndSettle();
      expect(find.byType(PrivateBankDetails), findsOneWidget);
      expect(find.text(account['iban']!), findsNothing);
      expect(find.text('Доступно только вам'), findsOneWidget);
      expect(find.text('Изменить'), findsOneWidget);
    },
  );
}
