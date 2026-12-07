import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/boss_finance_screen.dart';
import 'package:m1917/features/home/boss_ledger_screen.dart';
import 'package:m1917/features/home/boss_resources.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount, save;

class BossAdapter extends PanelAdapter {
  BossAdapter() {
    records['/boss/workers'] = [
      {'id': 'worker', 'full_name': 'Асан'},
    ];
    records['/boss/objects'] = [
      {'id': 'object', 'name': 'Объект №1', 'city_id': 'city'},
    ];
    records['/boss/pending-approvals'] = [
      {
        'id': 'request',
        'worker_user_id': 'worker',
        'status': 'PENDING_BOSS',
        'type': 'BONUS',
        'amount': '500',
        'currency': 'RUB',
        'period': '2026-10-01',
      },
    ];
    records['/boss/expenses'] = [
      {'id': 'expense', 'amount': '250', 'currency': 'RUB', 'status': 'DRAFT'},
    ];
    records['/boss/ledger/entry/corrections'] = [
      {
        'id': 'change',
        'revision': 1,
        'expected_amount': '500',
        'new_amount': '400',
        'reason': 'Уточнение',
      },
    ];
  }
  final reads = <RequestOptions>[];
  bool stale = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path.startsWith('/admin/catalog/')) {
      return super.fetch(options, requestStream, cancelFuture);
    }
    if (options.method == 'GET') {
      reads.add(options);
      final path = options.path.split('?').first;
      return ResponseBody.fromString(
        jsonEncode(
          path == '/boss/finance'
              ? [
                  {
                    'currency': 'RUB',
                    'approved_revenue': '500',
                    'approved_expenses': '250',
                    'net_profit': '250',
                  },
                ]
              : records[path] ?? [],
        ),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (stale && options.path.endsWith('/corrections')) {
      writes.add(options);
      return ResponseBody.fromString(
        '{"error":{"code":"stale_correction"}}',
        409,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (options.path.startsWith('/boss/approvals/')) {
      records['/boss/pending-approvals'] = [];
    }
    return super.fetch(options, requestStream, cancelFuture);
  }
}

void main() {
  testWidgets('ledger month arrows and picker update the reporting period', (
    tester,
  ) async {
    final adapter = BossAdapter();
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    await mount(tester, adapter, const BossFinanceScreen(ledger: true));
    await tester.tap(find.byTooltip('Предыдущий месяц'));
    await tester.pumpAndSettle();
    final period =
        '${previous.year}-${previous.month.toString().padLeft(2, '0')}-01';
    expect(
      adapter.reads.any((request) => request.path.contains('period=$period')),
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('month-picker')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(DropdownButton<int>),
      ),
      findsNWidgets(2),
    );
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('bank account edits use PUT and archival requires confirmation', (
    tester,
  ) async {
    final adapter = BossAdapter();
    adapter.records['/boss/bank-accounts'] = [
      {'id': 'bank', 'name': 'Основной', 'iban': 'GB82WEST12345698765432'},
    ];
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: bossResources['/boss/bank-accounts']!),
    );
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Изменить'));
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Название счёта *'),
      'Резервный',
    );
    await save(tester);
    expect(adapter.writes.single.method, 'PUT');
    expect(adapter.writes.single.path, '/boss/bank-accounts/bank');
    expect(adapter.writes.single.data['name'], 'Резервный');
    if (find.text('Действия').evaluate().isEmpty) {
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Действия').first);
    await tester.tap(find.text('Действия').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Архивировать'));
    await tester.tap(find.text('Архивировать'));
    await tester.pumpAndSettle();
    expect(adapter.writes, hasLength(1));
    await tester.tap(find.text('Архивировать').last);
    await tester.pumpAndSettle();
    expect(adapter.writes.last.method, 'DELETE');
    expect(adapter.writes.last.path, '/boss/bank-accounts/bank');
  });

  testWidgets('stale correction keeps draft and displays reload instruction', (
    tester,
  ) async {
    final adapter = BossAdapter()..stale = true;
    await mount(
      tester,
      adapter,
      const BossLedgerDetails(
        workerName: 'Асан',
        entry: {
          'id': 'entry',
          'amount': '500',
          'currency': 'RUB',
          'type': 'BONUS',
          'period': '2026-10-01',
        },
      ),
    );
    await tester.tap(find.text('Внести корректировку'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Новая сумма *'),
      '300',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Причина корректировки *'),
      'Уточнение суммы',
    );
    await save(tester);
    expect(
      find.text(
        'Сумма уже изменена. Закройте форму и заново откройте историю начисления.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Новая сумма *'),
          )
          .controller!
          .text,
      '300',
    );
    expect(adapter.writes.single.data['expected_amount'], '400');
  });

  testWidgets('invalid report range does not send request', (tester) async {
    final adapter = BossAdapter();
    await mount(tester, adapter, const BossFinanceScreen());
    await tester.tap(find.byKey(const Key('finance_filters')));
    await tester.pumpAndSettle();
    final before = adapter.reads.length;
    tester
            .widget<TextField>(find.widgetWithText(TextField, 'Дата с'))
            .controller!
            .text =
        '2026-10-31';
    tester
            .widget<TextField>(find.widgetWithText(TextField, 'Дата по'))
            .controller!
            .text =
        '2026-10-01';
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Применить').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    expect(adapter.reads, hasLength(before));
    expect(
      find.text('Дата окончания не может быть раньше даты начала.'),
      findsOneWidget,
    );
  });

  testWidgets('finance report fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, BossAdapter(), const BossFinanceScreen());
    await tester.scrollUntilVisible(
      find.text('Прибыль').first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
  for (final approve in [true, false]) {
    testWidgets(
      'payout decision $approve requires confirmation and refreshes',
      (tester) async {
        final adapter = BossAdapter();
        await mount(
          tester,
          adapter,
          AdminResourceScreen(
            resource: bossResources['/boss/pending-approvals']!,
          ),
        );
        final label = approve ? 'Одобрить выплату' : 'Отклонить выплату';
        await tester.tap(find.byType(ListTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(approve ? 'Одобрить' : 'Отклонить'));
        await tester.pumpAndSettle();
        expect(adapter.writes, isEmpty);
        await tester.tap(find.text('Отмена'));
        await tester.pumpAndSettle();
        expect(adapter.writes, isEmpty);
        await tester.tap(find.byType(ListTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(approve ? 'Одобрить' : 'Отклонить'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        expect(
          adapter.writes.single.path,
          '/boss/approvals/request/${approve ? 'approve' : 'reject'}',
        );
        expect(find.text(label), findsNothing);
        expect(adapter.reads.any((r) => r.path.startsWith('/admin/')), isFalse);
      },
    );
  }
  testWidgets('linked payroll expense has no independent mutation actions', (
    tester,
  ) async {
    final adapter = BossAdapter();
    adapter.records['/boss/expenses'] = [
      {
        'id': 'payroll-cost',
        'amount': '250',
        'currency': 'RUB',
        'status': 'APPROVED',
        'payroll_entry_id': 'ledger-entry',
      },
    ];
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: bossResources['/boss/expenses']!),
    );
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Изменить'), findsNothing);
    expect(find.text('Архивировать'), findsNothing);
    expect(find.text('Действия'), findsNothing);
    expect(adapter.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expense approval calls boss approve route', (tester) async {
    final adapter = BossAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: bossResources['/boss/expenses']!),
    );
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.ensureVisible(find.text('Действия').first);
    await tester.tap(find.text('Действия').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Подтвердить расход'));
    await tester.tap(find.text('Подтвердить расход'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Подтвердить расход').last);
    await tester.pumpAndSettle();
    expect(adapter.writes.single.path, '/boss/expenses/expense/approve');
  });
  testWidgets('expense receipt uses file upload instead of URL input', (
    tester,
  ) async {
    final resource = bossResources['/boss/expenses']!;
    await mount(
      tester,
      BossAdapter(),
      AdminForm(
        title: 'Расход',
        endpoint: resource.path,
        fields: resource.fields,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('upload_receipt')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('upload_receipt')), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Ссылка на чек'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('revenue creation uses boss selectors and exact API fields', (
    tester,
  ) async {
    final adapter = BossAdapter();
    final resource = bossResources['/boss/revenues']!;
    await mount(
      tester,
      adapter,
      AdminForm(
        title: 'Доход',
        fields: resource.fields,
        endpoint: resource.path,
        initial: const {
          'city_id': 'city',
          'object_id': 'object',
          'revenue_date': '2026-10-21',
          'amount': '1000',
          'currency': 'RUB',
          'category': 'Контракт',
        },
      ),
    );
    await save(tester);
    expect(adapter.writes.single.path, '/boss/revenues');
    expect(adapter.writes.single.data, {
      'city_id': 'city',
      'object_id': 'object',
      'revenue_date': '2026-10-21',
      'amount': '1000',
      'currency': 'RUB',
      'category': 'Контракт',
    });
    expect(adapter.reads.any((r) => r.path.startsWith('/admin/')), isFalse);
  });
  testWidgets('bank account accepts numbers without checksum validation', (
    tester,
  ) async {
    final adapter = BossAdapter();
    final resource = bossResources['/boss/bank-accounts']!;
    await mount(
      tester,
      adapter,
      AdminForm(
        title: 'Счёт',
        fields: resource.fields,
        endpoint: resource.path,
        initial: const {'name': 'Основной', 'iban': 'KZ9711155415991133323'},
      ),
    );
    await save(tester);
    expect(adapter.writes.single.data['iban'], 'KZ9711155415991133323');
  });
  testWidgets('correction uses latest amount and retains retry key', (
    tester,
  ) async {
    final adapter = BossAdapter()..failFirst = true;
    await mount(
      tester,
      adapter,
      const BossLedgerDetails(
        workerName: 'Асан',
        entry: {
          'id': 'entry',
          'worker_user_id': 'worker',
          'amount': '500',
          'currency': 'RUB',
          'type': 'BONUS',
          'period': '2026-10-01',
        },
      ),
    );
    await tester.tap(find.text('Внести корректировку'));
    await tester.pumpAndSettle();
    final expected = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Текущая сумма *'),
    );
    expect(expected.controller!.text, '400');
    expect(expected.enabled, isFalse);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Новая сумма *'),
      '0',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Причина корректировки *'),
      'Отмена начисления',
    );
    await save(tester);
    await save(tester);
    expect(adapter.writes, hasLength(2));
    expect(adapter.writes.last.data, {
      'expected_amount': '400',
      'new_amount': '0',
      'reason': 'Отмена начисления',
    });
    expect(
      adapter.writes.first.headers['Idempotency-Key'],
      adapter.writes.last.headers['Idempotency-Key'],
    );
    expect(find.text('История начисления'), findsOneWidget);
  });
  testWidgets('report sends date city object filters and resets', (
    tester,
  ) async {
    final adapter = BossAdapter();
    await mount(tester, adapter, const BossFinanceScreen());
    await tester.tap(find.byKey(const Key('finance_filters')));
    await tester.pumpAndSettle();
    tester
            .widget<TextField>(find.widgetWithText(TextField, 'Дата с'))
            .controller!
            .text =
        '2026-10-01';
    tester
            .widget<TextField>(find.widgetWithText(TextField, 'Дата по'))
            .controller!
            .text =
        '2026-10-31';
    await tester.pump();
    await tester.ensureVisible(
      find.byWidgetPredicate((w) => w is DropdownButtonFormField<String>).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate((w) => w is DropdownButtonFormField<String>).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Алматы').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byWidgetPredicate((w) => w is DropdownButtonFormField<String>).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate((w) => w is DropdownButtonFormField<String>).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Объект №1').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Применить'));
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    final report = adapter.reads.lastWhere(
      (r) =>
          Uri.parse(r.path).queryParameters['date_from'] == '2026-10-01' &&
          Uri.parse(r.path).queryParameters['date_to'] == '2026-10-31' &&
          Uri.parse(r.path).queryParameters['city_id'] == 'city' &&
          Uri.parse(r.path).queryParameters['object_id'] == 'object',
    );
    expect(Uri.parse(report.path).queryParameters, {
      'date_from': '2026-10-01',
      'date_to': '2026-10-31',
      'city_id': 'city',
      'object_id': 'object',
    });
    await tester.scrollUntilVisible(
      find.text('Сбросить').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Сбросить'));
    await tester.pumpAndSettle();
    expect(
      adapter.reads.lastWhere((r) => r.path == '/boss/finance').path,
      '/boss/finance',
    );
  });
}
