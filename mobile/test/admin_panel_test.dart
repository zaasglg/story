import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/admin_resources.dart';

class PanelAdapter implements HttpClientAdapter {
  final writes = <RequestOptions>[];
  final catalogReads = <RequestOptions>[];
  bool failFirst = false;
  bool failNextPage = false;
  final records = <String, List<Map<String, dynamic>>>{
    '/cities': [
      {'id': 'city', 'name': 'Алматы'},
    ],
    '/admin/workers': [
      {'id': 'worker', 'full_name': 'Асан', 'employee_id': 'EMP-01'},
    ],
    '/admin/brigades': [
      {'id': 'brigade', 'name': 'Бригада №1'},
    ],
    '/admin/masters': [
      {'id': 'master', 'full_name': 'Мастер'},
    ],
    '/admin/objects': [
      {'id': 'object', 'name': 'Объект №1'},
    ],
    '/admin/equipment': [],
    '/admin/work-days': [
      {
        'id': 'day',
        'worker_user_id': 'worker',
        'worker_name': 'Марат Иванов',
        'object_id': 'object',
        'object_name': 'Бизнес-центр',
        'brigade_id': 'brigade',
        'brigade_name': 'Бригада №3',
        'work_date': '2026-10-10',
        'check_in': '2026-10-10T10:00:00+05:00',
        'check_out': '2026-10-10T19:00:00+05:00',
        'hours': '8.00',
        'm3': '15.00',
        'status': 'DRAFT',
        'rate_per_m3': '600.00',
        'daily_earnings': '9000.00',
        'currency': 'KZT',
      },
    ],
    '/admin/change-requests': [
      {
        'id': 'change',
        'worker_user_id': 'worker',
        'status': 'PENDING',
        'changes': {'full_name': 'Новое имя'},
        'reason': 'Исправление',
      },
    ],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method != 'GET') {
      writes.add(options);
      if (failFirst && writes.length == 1) {
        return _response({
          'error': {'code': 'unavailable'},
        }, 503);
      }
      return _response({}, 200);
    }
    final uri = options.uri;
    if (uri.path.startsWith('/admin/catalog/')) {
      catalogReads.add(options);
      final segments = uri.pathSegments;
      final name = segments[2];
      final path = name == 'equipment-issues'
          ? '/admin/equipment/issues'
          : name == 'assignments'
          ? '/admin/workers'
          : '/admin/$name';
      final rows = records[path] ?? [];
      final labels = <String, String>{};
      for (final data in records.values) {
        for (final row in data) {
          if (row['full_name'] != null || row['name'] != null) {
            labels['${row['id']}'] = '${row['full_name'] ?? row['name']}';
          }
        }
      }
      if (segments.length > 3) {
        return _response({
          'item': rows.firstWhere((row) => row['id'] == segments[3]),
          'labels': labels,
        }, 200);
      }
      final q = uri.queryParameters['q']?.toLowerCase() ?? '';
      var filtered = rows
          .where((row) => row.toString().toLowerCase().contains(q))
          .toList();
      final city = uri.queryParameters['city_id'];
      if (city != null) {
        filtered = filtered.where((r) => r['city_id'] == city).toList();
      }
      final status = uri.queryParameters['status'];
      if (status != null) {
        filtered = filtered.where((r) => r['status'] == status).toList();
      }
      final offset = int.parse(uri.queryParameters['offset'] ?? '0');
      final limit = int.parse(uri.queryParameters['limit'] ?? '25');
      if (offset > 0 && failNextPage) return _response({}, 503);
      return _response({
        'items': filtered.skip(offset).take(limit).toList(),
        'total': filtered.length,
        'labels': labels,
        'sorts': ['date', 'name', 'status'],
        'statuses': ['ACTIVE', 'BLOCKED'],
        'has_city': true,
      }, 200);
    }
    return _response(records[options.path] ?? [], 200);
  }

  ResponseBody _response(Object data, int status) => ResponseBody.fromString(
    jsonEncode(data),
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
  @override
  void close({bool force = false}) {}
}

Future<void> mount(
  WidgetTester tester,
  PanelAdapter adapter,
  Widget child,
) async {
  final client = ApiClient(
    baseUrl: 'https://test.invalid',
    tokenStorage: MemoryTokenStorage(),
  );
  client.dio.httpClientAdapter = adapter;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Сохранить'),
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.text('Сохранить'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Сохранить'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sheet edit stays reachable while long details scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = PanelAdapter();
    adapter.records['/admin/workers']!.first['comment'] = List.filled(
      50,
      'Длинное описание сотрудника',
    ).join(' ');
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/workers']!),
    );
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    final edit = find.widgetWithText(FilledButton, 'Изменить');
    expect(edit.hitTestable(), findsOneWidget);
    final before = tester.getCenter(edit);
    await tester.drag(
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(edit), before);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(AdminForm), findsOneWidget);
    expect(adapter.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tariff cards expose object, rate and dates directly in one sheet',
    (tester) async {
      final adapter = PanelAdapter();
      adapter.records['/admin/tariffs'] = [
        {
          'id': 'tariff',
          'object_id': 'object',
          'object_name': 'Бизнес-центр Центральный',
          'rate_per_m3': '600.00',
          'currency': 'RUB',
          'effective_from': '2026-10-01',
        },
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(resource: adminResources['/admin/tariffs']!),
      );
      expect(find.text('Бизнес-центр Центральный'), findsOneWidget);
      expect(find.text('600 RUB/м³'), findsOneWidget);
      expect(find.text('С 01.10.2026'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('Сортировка'), findsNothing);
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(
        adapter.catalogReads.last.uri.path,
        '/admin/catalog/tariffs/tariff',
      );
      expect(find.text('Действует с'), findsOneWidget);
      expect(find.text('Карточка'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'city row opens editing directly and timezone is selected by label',
    (tester) async {
      final adapter = PanelAdapter();
      adapter.records['/admin/cities'] = [
        {'id': 'city', 'name': 'Орёл', 'timezone': 'Europe/Moscow'},
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(resource: adminResources['/admin/cities']!),
      );
      await tester.tap(find.text('Орёл'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Изменить город'), findsOneWidget);
      expect(find.byType(DropdownButton<String>), findsOneWidget);
      expect(find.text('Москва · UTC+03:00'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Алматы · UTC+05:00'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Алматы · UTC+05:00').last);
      await tester.pumpAndSettle();
      await save(tester);
      expect(adapter.writes.single.path, '/admin/cities/city');
      expect(adapter.writes.single.method, 'PATCH');
      expect(adapter.writes.single.data['timezone'], 'Asia/Almaty');
      expect(adapter.writes.single.data['name'], 'Орёл');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'city editor preserves an existing timezone outside the common list',
    (tester) async {
      final adapter = PanelAdapter();
      await mount(
        tester,
        adapter,
        AdminForm(
          title: 'Изменить город',
          endpoint: '/admin/cities/city',
          method: 'PATCH',
          initial: const {'name': 'Париж', 'timezone': 'Europe/Paris'},
          fields: adminResources['/admin/cities']!.editFields!,
        ),
      );
      expect(find.text('Europe/Paris'), findsOneWidget);
      await save(tester);
      expect(adapter.writes.single.data['timezone'], 'Europe/Paris');
    },
  );
  testWidgets(
    'worker assignment shows readable fields without duplicate references',
    (tester) async {
      final adapter = PanelAdapter();
      adapter.records['/admin/workers'] = [
        {
          'id': 'worker',
          'full_name': 'Руслан Ахметов',
          'employee_id': 'DEMO-006',
          'city': 'Lipetsk',
          'city_id': 'city',
          'brigade_name': 'Бригада №1',
          'assignment': {
            'brigade_id': 'brigade',
            'brigade_name': 'Бригада №1',
            'object_id': 'object',
            'object_name': 'ЖК Северный',
            'master_user_id': 'master',
            'effective_from': '2026-09-21T20:45:00+05:00',
          },
        },
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(resource: adminResources['/admin/workers']!),
      );
      await tester.tap(find.text('Руслан Ахметов'));
      await tester.pumpAndSettle();
      expect(find.text('Место работы'), findsOneWidget);
      expect(find.text('Бригада №1'), findsOneWidget);
      expect(find.text('ЖК Северный'), findsOneWidget);
      expect(find.text('Ответственный мастер'), findsOneWidget);
      expect(find.text('Мастер'), findsOneWidget);
      expect(find.text('Начало назначения'), findsOneWidget);
      expect(find.text('Липецк'), findsOneWidget);
      expect(find.text('Город'), findsOneWidget);
      expect(find.text('Назначение'), findsNothing);
      expect(find.text('Карточка'), findsNothing);
      expect(adapter.catalogReads.last.uri.pathSegments.length, 4);
      expect(find.text('Место работы'), findsOneWidget);
      expect(find.text('Бригада №1'), findsOneWidget);
      expect(find.text('ЖК Северный'), findsOneWidget);
      expect(find.text('Город'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('record details open in a sheet and closing keeps list compact', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = PanelAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/workers']!),
    );
    final row = find.byType(ListTile).first;
    final rowSize = tester.getSize(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNothing);
    expect(tester.getSize(row), rowSize);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.getSize(row), rowSize);
    expect(tester.takeException(), isNull);
  });
  testWidgets('cities support creating and editing without archival', (
    tester,
  ) async {
    final adapter = PanelAdapter();
    adapter.records['/admin/cities'] = [
      {'id': 'city-test', 'name': 'Алматы', 'timezone': 'Asia/Almaty'},
    ];
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/cities']!),
    );
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(AdminForm), findsOneWidget);
    expect(find.text('Архивировать'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'Астана');
    await save(tester);
    expect(adapter.writes.last.method, 'PATCH');
    expect(adapter.writes.last.path, '/admin/cities/city-test');
    expect(adapter.writes.last.data, {
      'name': 'Астана',
      'timezone': 'Asia/Almaty',
    });
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Караганда');
    await save(tester);
    expect(adapter.writes.last.method, 'POST');
    expect(adapter.writes.last.path, '/admin/cities');
    expect(adapter.writes.last.data, {
      'name': 'Караганда',
      'timezone': 'Europe/Moscow',
    });
  });
  testWidgets('catalog scroll appends records, retries and resets on search', (
    tester,
  ) async {
    final adapter = PanelAdapter();
    adapter.records['/admin/workers'] = List.generate(
      31,
      (i) => {
        'id': 'worker-$i',
        'full_name': 'Employee ${i.toString().padLeft(2, '0')}',
        'employee_id': 'EMP-$i',
        'status': 'ACTIVE',
      },
    );
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/workers']!),
    );
    expect(adapter.catalogReads.length, 1);
    adapter.failNextPage = true;
    final list = find.byType(ListView).first;
    await tester.drag(list, const Offset(0, -4000));
    await tester.pumpAndSettle();
    expect(adapter.catalogReads.last.uri.queryParameters['offset'], '25');
    expect(find.text('Не удалось загрузить ещё. Повторить'), findsOneWidget);
    final failedReads = adapter.catalogReads.length;
    await tester.pumpAndSettle();
    expect(adapter.catalogReads.length, failedReads);
    adapter.failNextPage = false;
    await tester.tap(find.text('Не удалось загрузить ещё. Повторить'));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('Employee 30'), findsOneWidget);
    final completeReads = adapter.catalogReads.length;
    await tester.drag(list, const Offset(0, 8000));
    await tester.pumpAndSettle();
    expect(find.text('Employee 00'), findsOneWidget);
    expect(adapter.catalogReads.length, completeReads);
    await tester.enterText(find.byType(TextField).first, 'Employee 30');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(adapter.catalogReads.last.uri.queryParameters['q'], 'Employee 30');
    expect(adapter.catalogReads.last.uri.queryParameters['offset'], '0');
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Employee 30'),
      ),
      findsOneWidget,
    );
    expect(find.text('Employee 00'), findsNothing);
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('По убыванию'));
    await tester.pumpAndSettle();
    expect(adapter.catalogReads.last.uri.queryParameters['direction'], 'asc');
    // Closing the panel must retain the selected sort and restore the list.
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(find.text('Готово').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('По возрастанию').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'record details fetch fresh data and resolve foreign references',
    (tester) async {
      final adapter = PanelAdapter();
      adapter.records['/admin/financial-requests'] = [
        {
          'id': 'request',
          'worker_user_id': 'worker',
          'amount': '100',
          'currency': 'RUB',
          'status': 'APPROVED',
        },
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(
          resource: adminResources['/admin/financial-requests']!,
        ),
      );
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('Карточка'), findsNothing);
      expect(adapter.catalogReads.last.uri.pathSegments.length, 4);
      expect(
        adapter.catalogReads.last.uri.path,
        '/admin/catalog/financial-requests/request',
      );
      expect(find.text('Сотрудник'), findsOneWidget);
      expect(find.text('Асан'), findsWidgets);
      expect(find.text('worker_user_id'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('filter drawer covers the shell header and bottom navigation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await mount(
      tester,
      PanelAdapter(),
      Scaffold(
        appBar: AppBar(title: const Text('Shell header')),
        bottomNavigationBar: const SizedBox(
          height: 80,
          child: Center(child: Text('Shell navigation')),
        ),
        body: AdminResourceScreen(resource: adminResources['/admin/workers']!),
      ),
    );
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Drawer)).dy, 0);
    expect(tester.getSize(find.byType(Drawer)).height, 844);
    expect(find.text('Shell header').hitTestable(), findsNothing);
    expect(find.text('Shell navigation').hitTestable(), findsNothing);
    await tester.tapAt(const Offset(5, 200));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    expect(find.text('Shell header').hitTestable(), findsOneWidget);
    expect(find.text('Shell navigation').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter drawer fits narrow screens and rejects invalid dates', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final adapter = PanelAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/workers']!),
    );
    await tester.ensureVisible(find.byTooltip('Фильтры'));
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.widgetWithText(TextField, 'Дата с'));
    tester
            .widget<TextField>(find.widgetWithText(TextField, 'Дата с'))
            .controller!
            .text =
        '2026-02-30';
    await tester.pump();
    await tester.ensureVisible(find.text('Применить даты'));
    final count = adapter.catalogReads.length;
    await tester.tap(find.text('Применить даты'));
    await tester.pumpAndSettle();
    expect(
      find.text('Укажите даты ГГГГ-ММ-ДД: начало не позже окончания.'),
      findsOneWidget,
    );
    expect(adapter.catalogReads.length, count);
    expect(tester.takeException(), isNull);
  });

  testWidgets('work day uses a compact summary without duplicate relations', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final adapter = PanelAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/work-days']!),
    );
    await tester.tap(find.text('Марат Иванов'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Марат Иванов'),
      ),
      findsOneWidget,
    );
    expect(find.text('Часы'), findsOneWidget);
    expect(find.text('8 ч 0 мин'), findsOneWidget);
    expect(find.text('15 м³'), findsOneWidget);
    expect(find.text('9 000 KZT'), findsNothing);
    expect(find.text('9000 KZT'), findsOneWidget);
    expect(find.text('Сотрудник: Марат Иванов'), findsNothing);
    expect(find.text('10.10.2026, 10:00 — 10.10.2026, 19:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('equipment creation returns to the list after successful save', (
    tester,
  ) async {
    final adapter = PanelAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/equipment']!),
    );
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Название *'),
      'Перфоратор',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Начальный остаток *'),
      '3',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Цена за единицу *'),
      '12500',
    );
    await save(tester);
    expect(adapter.writes.single.path, '/admin/equipment');
    expect(adapter.writes.single.data, {
      'name': 'Перфоратор',
      'quantity': 3,
      'price': '12500',
      'currency': 'RUB',
    });
    expect(find.text('Добавить'), findsOneWidget);
    expect(find.text('Сохранить'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'expense edit uses PUT, typed selectors and clears optional fields',
    (tester) async {
      final adapter = PanelAdapter();
      final resource = adminResources['/admin/expenses']!;
      await mount(
        tester,
        adapter,
        AdminForm(
          title: 'Расход',
          fields: resource.editFields!,
          endpoint: '/admin/expenses/expense',
          method: 'PUT',
          initial: const {
            'city_id': 'city',
            'object_id': 'object',
            'expense_date': '2026-10-21',
            'amount': '12.50',
            'currency': 'RUB',
            'category': 'other',
            'comment': 'old',
          },
        ),
      );
      final comment = find.widgetWithText(TextFormField, 'Комментарий');
      await tester.ensureVisible(comment);
      await tester.enterText(comment, '');
      await save(tester);
      expect(adapter.writes.single.method, 'PUT');
      expect(adapter.writes.single.path, '/admin/expenses/expense');
      expect(adapter.writes.single.data['city_id'], 'city');
      expect(adapter.writes.single.data['amount'], '12.50');
      expect(adapter.writes.single.data['comment'], isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'financial request retains draft and idempotency key across retry',
    (tester) async {
      final adapter = PanelAdapter()..failFirst = true;
      final resource = adminResources['/admin/financial-requests']!;
      await mount(
        tester,
        adapter,
        AdminForm(
          title: 'Выплата',
          fields: resource.fields,
          endpoint: resource.path,
          idempotent: true,
          initial: const {
            'worker_user_id': 'worker',
            'type': 'BONUS',
            'amount': '1200',
            'currency': 'RUB',
            'period': '2026-10-01',
            'reason': 'Премия',
          },
        ),
      );
      await save(tester);
      expect(adapter.writes, hasLength(1));
      await save(tester);
      expect(adapter.writes, hasLength(2));
      expect(adapter.writes[0].headers['Idempotency-Key'], isNotEmpty);
      expect(
        adapter.writes[0].headers['Idempotency-Key'],
        adapter.writes[1].headers['Idempotency-Key'],
      );
      expect(adapter.writes[1].data['reason'], 'Премия');
    },
  );

  testWidgets('invalid dates and negative expense never submit', (
    tester,
  ) async {
    final adapter = PanelAdapter();
    await mount(
      tester,
      adapter,
      AdminForm(
        title: 'Расход',
        fields: adminResources['/admin/expenses']!.fields,
        endpoint: '/admin/expenses',
        initial: const {
          'city_id': 'city',
          'expense_date': '2026-02-31',
          'amount': '-12',
        },
      ),
    );
    await save(tester);
    expect(adapter.writes, isEmpty);
    await tester.scrollUntilVisible(
      find.text('Дата в формате ГГГГ-ММ-ДД'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Дата в формате ГГГГ-ММ-ДД'), findsOneWidget);
  });

  testWidgets('profile decision requires confirmation and posts bool', (
    tester,
  ) async {
    final adapter = PanelAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/change-requests']!),
    );
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Действия').first);
    await tester.tap(find.text('Действия').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Одобрить'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Одобрить'));
    await tester.pumpAndSettle();
    expect(adapter.writes, isEmpty);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(adapter.writes, isEmpty);
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Действия').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Одобрить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Одобрить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Одобрить изменения'));
    await tester.pumpAndSettle();
    expect(
      adapter.writes.single.path,
      '/admin/change-requests/change/decision',
    );
    expect(adapter.writes.single.data, {'approve': true});
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'admin list fits narrow phone and revoked permits have no mutation actions',
    (tester) async {
      tester.view.reset();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final adapter = PanelAdapter();
      adapter.records['/admin/work-authorizations'] = [
        {
          'id': 'permit',
          'worker_user_id': 'worker',
          'reference': 'Допуск',
          'valid_from': '2026-10-01',
          'valid_until': '2026-10-31',
          'revoked_at': '2026-10-20',
        },
      ];
      await mount(
        tester,
        adapter,
        AdminResourceScreen(
          resource: adminResources['/admin/work-authorizations']!,
        ),
      );
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('Изменить'), findsNothing);
      expect(find.text('Отозвать'), findsNothing);
      expect(find.text('Действия'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
