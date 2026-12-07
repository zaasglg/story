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
import 'package:m1917/features/operations/employee_absences_screen.dart';

class _Adapter implements HttpClientAdapter {
  final periods = <Map<String, dynamic>>[];
  final writes = <RequestOptions>[];
  bool conflict = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Object body = periods;
    var status = 200;
    if (options.method != 'GET') {
      writes.add(options);
      if (conflict) {
        status = 409;
        body = {
          'error': {'code': 'absence_overlap'},
        };
      } else if (options.method == 'DELETE') {
        periods.clear();
        body = '';
        status = 204;
      } else {
        final row = {
          'id': 'period',
          'worker_user_id': 'worker',
          ...options.data as Map<String, dynamic>,
        };
        periods
          ..clear()
          ..add(row);
        body = row;
        status = options.method == 'POST' ? 201 : 200;
      }
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _mount(WidgetTester tester, _Adapter adapter) async {
  final api = ApiClient(
    baseUrl: 'https://test.invalid',
    tokenStorage: MemoryTokenStorage(),
  );
  api.dio.httpClientAdapter = adapter;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: EmployeeAbsencesScreen(
          workerId: 'worker',
          workerName: 'Асан',
          initialDate: DateTime(2026, 11, 9),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('admin creates sick leave, edits period type and cancels it', (
    tester,
  ) async {
    final adapter = _Adapter();
    await _mount(tester, adapter);
    await tester.tap(find.byKey(const Key('absence_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('absence_kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Больничный').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('absence_comment')),
      'Согласовано',
    );
    await tester.ensureVisible(find.byKey(const Key('absence_save')));
    await tester.tap(find.byKey(const Key('absence_save')));
    await tester.pumpAndSettle();
    expect(adapter.writes.single.data, {
      'kind': 'SICK_LEAVE',
      'date_from': '2026-11-09',
      'date_to': '2026-11-09',
      'comment': 'Согласовано',
    });
    expect(find.text('Больничный'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('absence_period_period')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('absence_kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выходной').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('absence_save')));
    await tester.pumpAndSettle();
    expect(adapter.writes.last.method, 'PUT');
    expect(find.text('Выходной'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('absence_period_period')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('absence_cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Отменить период'));
    await tester.pumpAndSettle();
    expect(adapter.writes.last.method, 'DELETE');
    expect(find.text('Периоды отсутствия не назначены'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed save keeps form and shows overlap explanation', (
    tester,
  ) async {
    final adapter = _Adapter()..conflict = true;
    await _mount(tester, adapter);
    await tester.tap(find.byKey(const Key('absence_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('absence_save')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'На эти даты уже назначено отсутствие. Измените существующий период.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('absence_save')), findsOneWidget);
    expect(adapter.periods, isEmpty);
  });
}
