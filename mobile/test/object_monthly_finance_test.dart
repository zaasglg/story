import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/boss_objects_screen.dart';
import 'package:m1917/features/home/boss_object_finance_screen.dart';

import 'admin_panel_test.dart' show mount;
import 'boss_panel_test.dart' show BossAdapter;

class ObjectReportAdapter extends BossAdapter {
  ObjectReportAdapter() {
    records['/boss/objects'] = [
      {
        'id': 'one',
        'name': 'Нысан №1',
        'city_id': 'lipetsk',
        'city_name': 'Липецк',
        'address': 'Липецк, ул. Строителей, 10',
        'status': 'ACTIVE',
      },
      {
        'id': 'two',
        'name': 'Нысан №2',
        'city_id': 'lipetsk',
        'city_name': 'Липецк',
        'address': 'Мира, 20',
        'status': 'ACTIVE',
      },
      {
        'id': 'three',
        'name': 'Другой город',
        'city_id': 'kursk',
        'city_name': 'Курск',
        'address': 'Ленина, 30',
        'status': 'PLANNED',
      },
    ];
    records['/admin/objects'] = records['/boss/objects']!;
  }
  final reportReads = <RequestOptions>[];
  bool failReport = false;
  bool failMonths = false;
  bool emptyReport = false;
  bool multiCurrency = false;
  bool breakdown = false;

  ResponseBody json(Object value, [int status = 200]) =>
      ResponseBody.fromString(
        jsonEncode(value),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.uri.path.startsWith('/boss/finance/object/')) {
      if (options.uri.path.endsWith('/months')) {
        return failMonths ? json({}, 503) : json(['2026-09-01', '2026-08-01']);
      }
      if (options.uri.path.endsWith('/operations')) {
        return json([
          {
            'date': '2026-09-15',
            'kind': 'expense',
            'category': 'material',
            'comment': 'Поставка бетона',
            'amount': '40000.00',
            'currency': 'RUB',
          },
        ]);
      }
      reportReads.add(options);
      if (failReport) return json({}, 503);
      if (emptyReport) return json([]);
      final previous = options.uri.queryParameters['date_from'] == '2026-08-01';
      return json([
        {
          'currency': 'RUB',
          if (breakdown)
            'expense_breakdown': [
              {'category': 'salary', 'amount': '120000.00'},
              {'category': 'material', 'amount': '40000.00'},
              {'category': 'transport', 'amount': '25000.00'},
              {'category': 'equipment', 'amount': '15000.00'},
              {'category': 'accommodation', 'amount': '10000.00'},
              {'category': 'food', 'amount': '10000.00'},
            ],
          'approved_revenue': previous ? '100000.00' : '350000.00',
          'approved_expenses': previous ? '120000.00' : '220000.00',
          'net_profit': previous ? '-20000.00' : '130000.00',
        },
        if (multiCurrency)
          {
            'currency': 'KZT',
            'approved_revenue': '700000.00',
            'approved_expenses': '300000.00',
            'net_profit': '400000.00',
          },
      ]);
    }
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  testWidgets(
    'approved expense categories remain readable on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final adapter = ObjectReportAdapter()..breakdown = true;
      await mount(
        tester,
        adapter,
        BossObjectFinanceScreen(
          workObject: adapter.records['/boss/objects']!.first,
          initialMonth: DateTime(2026, 9),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Расходы по категориям',
        'Зарплата',
        'Материалы',
        'Транспорт',
        'Оборудование',
        'Проживание',
        'Питание',
      ]) {
        await tester.ensureVisible(find.text(label).first);
        expect(find.text(label), findsWidgets);
      }
      expect(find.text('120\u00a0000,00\u00a0₽'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unified object catalogue opens finances from object details', (
    tester,
  ) async {
    final adapter = ObjectReportAdapter();
    await mount(tester, adapter, const BossObjectsScreen());
    expect(find.text('Нысан №1'), findsOneWidget);
    expect(find.text('Управление объектами'), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.text('Нысан №1'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byKey(const ValueKey('object_detail_tab_0')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Финансы за месяц'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Финансы за месяц'), findsOneWidget);
    expect(adapter.reportReads, isNotEmpty);
    expect(adapter.reportReads.last.uri.path, '/boss/finance/object/one');
    expect(adapter.writes, isEmpty);
  });
  testWidgets('switching history month changes dates and shows a real loss', (
    tester,
  ) async {
    final adapter = ObjectReportAdapter();
    await mount(
      tester,
      adapter,
      const BossObjectFinanceScreen(
        workObject: {'id': 'one', 'name': 'Нысан №1'},
      ),
    );
    await tester.tap(find.byTooltip('Предыдущий месяц'));
    await tester.pumpAndSettle();
    expect(adapter.reportReads.last.uri.queryParameters, {
      'date_from': '2026-08-01',
      'date_to': '2026-08-31',
    });
    expect(find.text('-20\u00a0000,00\u00a0₽'), findsOneWidget);
  });
  testWidgets('December and January requests use exact calendar boundaries', (
    tester,
  ) async {
    final adapter = ObjectReportAdapter();
    await mount(
      tester,
      adapter,
      BossObjectFinanceScreen(
        workObject: const {'id': 'one', 'name': 'Нысан №1'},
        initialMonth: DateTime(2026, 12),
      ),
    );
    expect(adapter.reportReads.last.uri.queryParameters, {
      'date_from': '2026-12-01',
      'date_to': '2026-12-31',
    });
    await tester.tap(find.byTooltip('Следующий месяц'));
    await tester.pumpAndSettle();
    expect(adapter.reportReads.last.uri.queryParameters, {
      'date_from': '2027-01-01',
      'date_to': '2027-01-31',
    });
  });
  testWidgets(
    'currencies stay separate and empty reports do not invent zeros',
    (tester) async {
      final adapter = ObjectReportAdapter()..multiCurrency = true;
      await mount(
        tester,
        adapter,
        const BossObjectFinanceScreen(
          workObject: {'id': 'one', 'name': 'Нысан №1'},
        ),
      );
      expect(find.text('130\u00a0000,00\u00a0₽'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('400\u00a0000,00\u00a0₸'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('400\u00a0000,00\u00a0₸'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      adapter.emptyReport = true;
      await mount(
        tester,
        adapter,
        const BossObjectFinanceScreen(
          workObject: {'id': 'one', 'name': 'Нысан №1'},
        ),
      );
      expect(
        find.text('За этот месяц нет подтверждённых доходов и расходов.'),
        findsOneWidget,
      );
      expect(find.text('0,00\u00a0₽'), findsNothing);
    },
  );
  testWidgets('report failure can be retried without changing month', (
    tester,
  ) async {
    final adapter = ObjectReportAdapter()..failReport = true;
    await mount(
      tester,
      adapter,
      const BossObjectFinanceScreen(
        workObject: {'id': 'one', 'name': 'Нысан №1'},
      ),
    );
    expect(find.text('Не удалось загрузить отчёт'), findsOneWidget);
    adapter.failReport = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('130\u00a0000,00\u00a0₽'), findsOneWidget);
  });
  testWidgets('report fits narrow screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(
      tester,
      ObjectReportAdapter(),
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.5)),
          child: const BossObjectFinanceScreen(
            workObject: {
              'id': 'one',
              'name': 'Длинное название строительного объекта №1',
            },
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('month discovery failure retries before loading financial data', (
    tester,
  ) async {
    final adapter = ObjectReportAdapter()..failMonths = true;
    await mount(
      tester,
      adapter,
      const BossObjectFinanceScreen(
        workObject: {'id': 'one', 'name': 'Нысан №1'},
      ),
    );
    expect(find.text('Не удалось загрузить отчёт'), findsOneWidget);
    expect(adapter.reportReads, isEmpty);
    adapter.failMonths = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('130\u00a0000,00\u00a0₽'), findsOneWidget);
  });
}
