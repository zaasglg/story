import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/audit_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

void main() {
  final records = [
    {
      'action': 'AUTH_SESSION_REVOKED',
      'entity_type': 'auth_session',
      'succeeded': true,
      'created_at': '2026-11-01T10:08:00Z',
    },
    {
      'action': 'SALARY_CHANGE_REQUESTED',
      'entity_type': 'financial_request',
      'succeeded': true,
      'created_at': '2026-11-01T10:07:00Z',
    },
    {
      'action': 'SALARY_ACCOUNT_READ',
      'entity_type': 'worker',
      'succeeded': true,
      'created_at': '2026-11-01T10:06:00Z',
    },
    {
      'action': 'WORKER_ASSIGNED',
      'entity_type': 'worker_assignment',
      'succeeded': true,
      'created_at': '2026-11-01T10:05:00Z',
    },
    {
      'action': 'AUTHORIZATION_DENIED',
      'entity_type': 'UNKNOWN_ENTITY',
      'succeeded': false,
      'created_at': '2026-11-01T10:04:00Z',
    },
    {
      'action': 'FUTURE_UNKNOWN_ACTION',
      'entity_type': 'UNKNOWN_ENTITY',
      'succeeded': true,
      'created_at': null,
    },
  ];

  testWidgets(
    'boss audit displays human labels without technical identifiers',
    (tester) async {
      await mount(
        tester,
        PanelAdapter(),
        ProviderScope(
          overrides: [
            managementListProvider.overrideWith((ref, path) async => records),
          ],
          child: const AuditScreen(boss: true),
        ),
      );
      expect(find.text('Полный журнал действий'), findsOneWidget);
      expect(find.text('Выход из системы'), findsOneWidget);
      expect(find.text('Запрошено изменение зарплаты'), findsOneWidget);
      expect(find.text('Просмотр зарплатного счёта'), findsOneWidget);
      expect(find.text('AUTH_SESSION_REVOKED'), findsNothing);
      expect(find.textContaining('financial_request'), findsNothing);
      await tester.scrollUntilVisible(find.text('Действие в системе'), 180);
      expect(find.text('Не выполнено'), findsOneWidget);
      expect(find.text('FUTURE_UNKNOWN_ACTION'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('boss audit opens before and after values', (tester) async {
    await mount(
      tester,
      PanelAdapter(),
      ProviderScope(
        overrides: [
          managementListProvider.overrideWith(
            (ref, path) async => [
              {
                'action': 'DATA_CHANGED',
                'entity_type': 'revenues',
                'succeeded': true,
                'created_at': '2026-11-01T10:00:00Z',
                'actor_name': 'Synthetic Boss',
                'old_value': {'amount': '500.00'},
                'new_value': {'amount': '700.00'},
              },
            ],
          ),
        ],
        child: const AuditScreen(boss: true),
      ),
    );
    await tester.tap(find.text('Изменены данные'));
    await tester.pumpAndSettle();
    expect(find.text('500.00 → 700.00'), findsOneWidget);
    expect(find.text('Сумма'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('audit fits a narrow phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(
      tester,
      PanelAdapter(),
      ProviderScope(
        overrides: [
          managementListProvider.overrideWith((ref, path) async => records),
        ],
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 900),
            textScaler: TextScaler.linear(1.6),
          ),
          child: const AuditScreen(boss: false),
        ),
      ),
    );
    expect(find.text('История ваших действий'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Действие в системе'), 200);
    expect(tester.takeException(), isNull);
  });
}
