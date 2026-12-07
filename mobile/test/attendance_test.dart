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
import 'package:m1917/features/operations/attendance_screen.dart';
import 'package:m1917/core/widgets/employee_photo.dart';

class AttendanceAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool fail = false;
  int total = 1;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Object body;
    if (options.path == '/admin/cities') {
      body = [
        {'id': 'city1', 'name': 'Липецк'},
      ];
    } else if (options.path == '/admin/objects') {
      body = [
        {'id': 'obj1', 'name': 'Объект 1', 'city_id': 'city1'},
      ];
    } else {
      body = {
        'total': total,
        'arrived': 1,
        'hours': '10.27',
        'counts': {'WORKING': 0, 'FINISHED': 1, 'NOT_ARRIVED': 0, 'ABSENT': 0},
        'items': [
          for (
            var index = int.parse(options.uri.queryParameters['offset'] ?? '0');
            index < total &&
                index <
                    int.parse(options.uri.queryParameters['offset'] ?? '0') +
                        int.parse(options.uri.queryParameters['limit'] ?? '25');
            index++
          )
            {
              'id': 'shift-$index',
              'worker_name': 'Асан',
              'work_date': '2026-10-31',
              'state': 'FINISHED',
              'hours': '10.27',
              'object_name': 'Объект 1',
              'brigade_name': 'Бригада 2',
              'timezone': 'Europe/Moscow',
              'check_in': '2026-10-31T08:47:00+03:00',
              'check_out': '2026-10-31T19:03:00+03:00',
              'events': [
                {
                  'action': 'CHECK_IN',
                  'recorded_at': '2026-10-31T08:47:00+03:00',
                  'actor_name': 'Мастер Пётр',
                  'brigade_name': 'Бригада 2',
                  'object_name': 'Объект 1',
                },
              ],
            },
        ],
      };
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      fail ? 500 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> mount(
  WidgetTester tester,
  AttendanceAdapter adapter, {
  bool admin = false,
  bool master = false,
  VoidCallback? onScan,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final client = ApiClient(
    baseUrl: 'https://test.invalid',
    tokenStorage: MemoryTokenStorage(),
  );
  client.dio.httpClientAdapter = adapter;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(client)],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: AttendanceScreen(admin: admin, master: master, onScan: onScan),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('master sees today team without QR scanning', (tester) async {
    final adapter = AttendanceAdapter();
    var scanned = false;
    await mount(tester, adapter, master: true, onScan: () => scanned = true);
    final request = adapter.requests
        .where((request) => request.uri.path == '/master/attendance-summary')
        .single;
    expect(request.uri.path, '/master/attendance-summary');
    expect(request.uri.queryParameters.containsKey('work_date'), isFalse);
    expect(find.text('Моя бригада сегодня'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is DropdownButtonFormField<String>,
      ),
      findsNothing,
    );
    expect(find.text('Асан'), findsOneWidget);
    expect(find.byType(EmployeePhoto), findsOneWidget);
    expect(find.text('А'), findsOneWidget);
    expect(find.textContaining('Бригада 2'), findsOneWidget);
    expect(find.textContaining('Приход: 31.10.2026, 08:47'), findsOneWidget);
    expect(find.text('Сканировать QR'), findsNothing);
    expect(scanned, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final count = adapter.requests.length;
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(adapter.requests.length, greaterThan(count));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'worker history shows scan context and object-local time on a phone',
    (tester) async {
      final adapter = AttendanceAdapter();
      await mount(tester, adapter);
      expect(
        adapter.requests.single.uri.path,
        '/workers/me/attendance-history',
      );
      expect(find.textContaining('10 ч 16 мин'), findsOneWidget);
      await tester.tap(find.text('31.10.2026'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('Приход: 31.10.2026, 08:47'), findsOneWidget);
      expect(find.text('Приход'), findsOneWidget);
      expect(find.text('31.10.2026, 08:47'), findsOneWidget);
      expect(find.text('Отметил: Мастер Пётр'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('admin summary filters by object and city and refreshes', (
    tester,
  ) async {
    final adapter = AttendanceAdapter();
    await mount(tester, adapter, admin: true);
    expect(find.text('Пришли'), findsOneWidget);
    expect(find.text('Отсутствуют'), findsOneWidget);
    await tester.tap(
      find
          .byWidgetPredicate(
            (widget) => widget is DropdownButtonFormField<String>,
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Липецк').last);
    await tester.pumpAndSettle();
    expect(adapter.requests.last.uri.queryParameters['city_id'], 'city1');
    await tester.tap(
      find
          .byWidgetPredicate(
            (widget) => widget is DropdownButtonFormField<String>,
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Объект 1').last);
    await tester.pumpAndSettle();
    expect(adapter.requests.last.uri.queryParameters['object_id'], 'obj1');
    final before = adapter.requests.length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(adapter.requests.length, greaterThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'history loads more on scroll and refresh errors do not show stale success',
    (tester) async {
      final adapter = AttendanceAdapter()..total = 26;
      await mount(tester, adapter);
      expect(adapter.requests.length, 1);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.uri.queryParameters['offset'], '25');
      expect(adapter.requests.last.uri.queryParameters['limit'], '25');
      final loadedRequests = adapter.requests.length;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(adapter.requests.length, loadedRequests);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 10000));
      await tester.pumpAndSettle();
      adapter.fail = true;
      await tester.tap(find.byTooltip('Обновить'));
      await tester.pumpAndSettle();
      expect(
        find.text('Не удалось обновить данные. Повторить'),
        findsOneWidget,
      );
      expect(find.textContaining('Ушёл •'), findsNothing);
    },
  );
}
