import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/home/worker_dashboard.dart';
import 'package:m1917/features/news/data/news_repository.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';

class _CheckoutAdapter implements HttpClientAdapter {
  final pending = Completer<void>();
  final requests = <RequestOptions>[];
  bool finished = false;
  bool fail = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.method == 'POST') {
      await pending.future;
      if (fail) {
        return ResponseBody.fromString(
          jsonEncode({
            'error': {'code': 'shift_conflict'},
          }),
          409,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      finished = true;
    }
    return ResponseBody.fromString(
      jsonEncode({
        'server_time': '2026-11-09T17:15:00+03:00',
        'utc_offset_minutes': 180,
        'work_date': '2026-11-09',
        'attendance_id': 'shift-id',
        'state': finished ? 'FINISHED' : 'WORKING',
        'can_check_out': !finished,
        'check_in': '2026-11-09T09:00:00+03:00',
        'check_out': finished ? '2026-11-09T17:15:00+03:00' : null,
        'attendance_hours': finished ? '8.25' : '1',
        'hours': '0',
        'm3': '0',
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _mount(WidgetTester tester, _CheckoutAdapter adapter) async {
  final api = ApiClient(
    baseUrl: 'https://test.invalid',
    tokenStorage: MemoryTokenStorage(),
  );
  api.dio.httpClientAdapter = adapter;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        ownProfileProvider.overrideWith(
          (ref) async => const WorkerSummary(
            id: 'worker',
            fullName: 'Асан',
            city: null,
            brigadeName: null,
          ),
        ),
        newsOverviewProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: WorkerDashboard(
            onWork: () {},
            onCalendar: () {},
            onPass: () {},
            onChat: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('worker_shift_action')));
}

void main() {
  testWidgets(
    'worker departure sends one request and displays saved departure time',
    (tester) async {
      final adapter = _CheckoutAdapter();
      await _mount(tester, adapter);
      expect(find.text('Ушёл'), findsOneWidget);
      await tester.tap(find.byKey(const Key('worker_shift_action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('worker_shift_action')),
      );
      expect(button.onPressed, isNull);
      expect(adapter.requests.where((r) => r.method == 'POST').length, 1);
      expect(
        adapter.requests.last.path,
        '/workers/me/shifts/shift-id/check-out',
      );
      adapter.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Смена завершена'), findsOneWidget);
      expect(find.text('17:15'), findsOneWidget);
      expect(find.text('Ушёл'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('failed departure does not show a finished shift', (
    tester,
  ) async {
    final adapter = _CheckoutAdapter()..fail = true;
    await _mount(tester, adapter);
    await tester.tap(find.byKey(const Key('worker_shift_action')));
    adapter.pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ушёл'), findsOneWidget);
    expect(find.text('Смена завершена'), findsNothing);
    expect(
      find.text('Не удалось закрыть смену. Обратитесь к администратору.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
