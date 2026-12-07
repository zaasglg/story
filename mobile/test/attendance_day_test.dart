import 'dart:async';

import 'package:m1917/features/operations/attendance_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/operations/attendance_day_screen.dart';

import 'attendance_test.dart' show AttendanceAdapter;

void main() {
  testWidgets('background refresh keeps rows visible without loading bar', (
    tester,
  ) async {
    final pending = Completer<Map<String, dynamic>>();
    var requests = 0;
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = AttendanceAdapter();
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        attendancePageProvider.overrideWith((ref, path) {
          requests++;
          if (requests > 1) return pending.future;
          return Future.value({
            'total': 1,
            'arrived': 0,
            'items': [
              {
                'id': 'shift',
                'worker_user_id': 'worker',
                'worker_name': 'Test Worker',
                'check_in': null,
                'state': 'UNSCHEDULED',
              },
            ],
          });
        }),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: AttendanceDayScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Test Worker'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    container.invalidate(attendancePageProvider);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(requests, 2);
    expect(find.text('Test Worker'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    pending.complete({
      'total': 1,
      'arrived': 1,
      'items': [
        {
          'id': 'shift',
          'worker_user_id': 'worker',
          'worker_name': 'Test Worker',
          'check_in': '2026-11-09T08:00:00+03:00',
          'state': 'WORKING',
        },
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('Пришёл'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets(
    'daily attendance shows check-in and changes date and search query',
    (tester) async {
      final adapter = AttendanceAdapter();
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
            home: const Scaffold(body: AttendanceDayScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Асан'), findsOneWidget);
      expect(find.text('08:47'), findsOneWidget);
      expect(find.text('Пришли'), findsOneWidget);
      final initialDate =
          adapter.requests.last.uri.queryParameters['work_date'];
      await tester.tap(find.byKey(const Key('attendance_previous_day')));
      await tester.pumpAndSettle();
      expect(
        adapter.requests.last.uri.queryParameters['work_date'],
        isNot(initialDate),
      );
      await tester.enterText(
        find.byKey(const Key('attendance_search')),
        'Асан',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.uri.queryParameters['q'], 'Асан');
      await tester.tap(find.widgetWithText(ListTile, 'Асан'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Приход'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
