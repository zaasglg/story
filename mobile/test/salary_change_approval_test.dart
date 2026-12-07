import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/admin_resources.dart';
import 'package:m1917/features/home/boss_resources.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;
import 'boss_panel_test.dart' show BossAdapter;

class _SalaryAdapter extends PanelAdapter {
  bool pending = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.method == 'GET' && options.uri.path == '/admin/salary-ledger') {
      return ResponseBody.fromString(
        jsonEncode([
          {
            'id': 'salary',
            'worker_user_id': 'worker',
            'worker_name': 'Сергей Иванов',
            'type': 'SALARY',
            'amount': '120000.00',
            'original_amount': '120000.00',
            'currency': 'RUB',
            'period': '2026-10-01',
            'expected_revision': 0,
            'status': pending ? 'PENDING_BOSS' : 'APPROVED',
          },
        ]),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.method == 'POST' && options.path.endsWith('/change-requests')) {
      pending = true;
    }
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  testWidgets('admin submits proposal without changing current salary', (
    tester,
  ) async {
    final adapter = _SalaryAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/salary-ledger']!),
    );
    await tester.tap(find.text('Сергей Иванов'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Запросить изменение'));
    await tester.pumpAndSettle();
    final current = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Текущая сумма *'),
    );
    expect(current.enabled, isFalse);
    expect(current.controller!.text, '120000.00');
    expect(find.text('Версия начисления'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Новая сумма *'),
      '150000',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Причина изменения *'),
      'Повышение',
    );
    await tester.ensureVisible(find.text('Отправить на одобрение'));
    await tester.tap(find.text('Отправить на одобрение'));
    await tester.pumpAndSettle();
    expect(
      adapter.writes.single.path,
      '/admin/salary-ledger/salary/change-requests',
    );
    expect(adapter.writes.single.data, {
      'expected_amount': '120000.00',
      'expected_revision': 0,
      'new_amount': '150000',
      'reason': 'Повышение',
    });
    expect(adapter.writes.single.headers['Idempotency-Key'], isNotEmpty);
    expect(find.text('Ожидает одобрения'), findsOneWidget);
    await tester.tap(find.text('Сергей Иванов'));
    await tester.pumpAndSettle();
    expect(find.text('120000.00 RUB'), findsOneWidget);
    expect(find.text('Запросить изменение'), findsNothing);
  });
  for (final approve in [true, false]) {
    testWidgets('boss sees salary comparison and chooses $approve', (
      tester,
    ) async {
      final adapter = BossAdapter();
      adapter.records['/boss/pending-approvals'] = [
        {
          'id': 'change',
          'worker_user_id': 'worker',
          'type': 'SALARY_CHANGE',
          'expected_amount': '120000.00',
          'amount': '150000.00',
          'currency': 'RUB',
          'period': '2026-10-01',
          'reason': 'Повышение',
          'status': 'PENDING_BOSS',
        },
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(
          resource: bossResources['/boss/pending-approvals']!,
        ),
      );
      expect(find.text('120000.00 → 150000.00 RUB'), findsOneWidget);
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('120000.00 RUB'), findsOneWidget);
      expect(find.text('150000.00 RUB'), findsOneWidget);
      expect(find.text('Повышение'), findsOneWidget);
      await tester.tap(find.text(approve ? 'Одобрить' : 'Отклонить'));
      await tester.pumpAndSettle();
      expect(adapter.writes, isEmpty);
      await tester.tap(
        find.text(
          approve
              ? 'Одобрить изменение зарплаты'
              : 'Отклонить изменение зарплаты',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        adapter.writes.single.path,
        '/boss/approvals/change/${approve ? 'approve' : 'reject'}',
      );
    });
  }
  testWidgets('boss bell opens real inbox and links to approval queue', (
    tester,
  ) async {
    final adapter = BossAdapter();
    adapter.records['/me/notifications'] = [
      {
        'id': 'notice',
        'title': 'Запрос на изменение зарплаты',
        'body': 'Сергей Иванов: 120000 → 150000 RUB',
        'read_at': null,
      },
    ];
    await mount(
      tester,
      adapter,
      const ManagementPanelScreen(role: UserRole.boss),
    );
    await tester.tap(find.byTooltip('Уведомления'));
    await tester.pumpAndSettle();
    expect(find.text('Запрос на изменение зарплаты'), findsOneWidget);
    expect(find.text('Сергей Иванов: 120000 → 150000 RUB'), findsOneWidget);
    await tester.tap(find.text('Открыть согласования'));
    await tester.pumpAndSettle();
    expect(find.text('Келісімдер'), findsOneWidget);
    expect(find.text('Открыть согласования'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
