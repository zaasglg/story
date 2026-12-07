import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/admin_resources.dart';
import 'package:m1917/features/home/boss_resources.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;
import 'boss_panel_test.dart' show BossAdapter;

void main() {
  final kinds = [
    ('BONUS', '10000.00', 'Бонус · +10000 RUB', '+10000.00 RUB'),
    ('PENALTY', '5000.00', 'Штраф · −5000 RUB', '−5000.00 RUB'),
    ('ADVANCE', '30000.00', 'Аванс · 30000 RUB', '30000.00 RUB'),
  ];
  for (final (kind, amount, subtitle, details) in kinds) {
    final record = {
      'id': 'request',
      'worker_user_id': 'worker',
      'type': kind,
      'amount': amount,
      'currency': 'RUB',
      'period': '2026-10-01',
      'reason': 'Основание операции',
      'status': 'PENDING_BOSS',
    };
    testWidgets('$kind stays pending and admin cannot approve it', (
      tester,
    ) async {
      final adapter = PanelAdapter();
      adapter.records['/admin/financial-requests'] = [record];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(
          resource: adminResources['/admin/financial-requests']!,
        ),
      );
      expect(find.text(subtitle), findsOneWidget);
      expect(find.text('Ожидает одобрения'), findsOneWidget);
      await tester.tap(find.text(subtitle));
      await tester.pumpAndSettle();
      expect(find.text(details), findsOneWidget);
      expect(
        find.text(
          'Ожидает одобрения руководителя. В итоговый расчёт не включено.',
        ),
        findsOneWidget,
      );
      expect(find.text('Одобрить'), findsNothing);
      expect(find.text('Отклонить'), findsNothing);
      expect(find.text('Изменить'), findsNothing);
    });
    testWidgets('boss can approve $kind only after confirmation', (
      tester,
    ) async {
      final adapter = BossAdapter();
      adapter.records['/boss/pending-approvals'] = [record];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(
          resource: bossResources['/boss/pending-approvals']!,
        ),
      );
      await tester.tap(find.text(subtitle));
      await tester.pumpAndSettle();
      expect(find.text(details), findsOneWidget);
      await tester.tap(find.text('Одобрить'));
      await tester.pumpAndSettle();
      expect(adapter.writes, isEmpty);
      if (kind == 'ADVANCE') {
        expect(
          find.textContaining('уменьшит остаток к выплате'),
          findsOneWidget,
        );
      }
      if (kind == 'PENALTY') {
        expect(
          find.textContaining('уменьшит начисленную сумму'),
          findsOneWidget,
        );
      }
      await tester.tap(find.text('Одобрить выплату'));
      await tester.pumpAndSettle();
      expect(adapter.writes.single.path, '/boss/approvals/request/approve');
    });
  }
  testWidgets('admin creation clearly sends a request for approval', (
    tester,
  ) async {
    await mount(
      tester,
      PanelAdapter(),
      AdminResourceScreen(
        resource: adminResources['/admin/financial-requests']!,
      ),
    );
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Отправить на одобрение'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Отправить на одобрение'), findsOneWidget);
    expect(find.text('Сохранить'), findsNothing);
  });
}
