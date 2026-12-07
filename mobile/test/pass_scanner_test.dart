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
import 'package:m1917/features/operations/pass_scanner_screen.dart';
import 'package:m1917/features/operations/attendance_screen.dart';

const token = 'test_qr_token_abcdefghijklmnopqrstuvwxyz1234';

class ScanAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 200;
  String? errorCode;
  String? shiftState;
  String passStatus = 'ACTIVE';
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(
        errorCode != null
            ? {
                'error': {'code': errorCode},
              }
            : {
                'status': passStatus,
                if (shiftState != null) 'state': shiftState,
                if (shiftState != null) 'check_in': '2026-10-31T08:47:00+03:00',
                if (shiftState == 'FINISHED')
                  'check_out': '2026-10-31T19:03:00+03:00',
                if (shiftState != null) 'hours': '10.27',
                if (shiftState != null)
                  'worked_minutes': shiftState == 'FINISHED' ? 616 : 0,
                if (shiftState != null) 'object_name': 'Липецк №1',
                if (shiftState != null) 'actor_name': 'Мастер Ерлан',
                if (shiftState != null)
                  'recorded_at': '2026-10-31T19:03:00+03:00',
                'full_name': 'Асан Оразғали',
                'employee_id': 'EMP-17',
                'city': 'Алматы',
                'brigade': 'Бригада 1',
                'issued_equipment': [
                  {'name': 'Каска', 'quantity': 1},
                ],
              },
      ),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> mountScanner(
  WidgetTester tester,
  ScanAdapter adapter, {
  PassCameraBuilder? camera,
  bool master = false,
}) async {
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
          body: PassScannerScreen(cameraBuilder: camera, master: master),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> manualScan(WidgetTester tester, String value) async {
  await tester.enterText(find.byType(TextField), value);
  await tester.tap(find.text('Проверить код'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('successful master scan refreshes the active team summary', (
    tester,
  ) async {
    final adapter = ScanAdapter()..shiftState = 'WORKING';
    await mountScanner(tester, adapter, master: true);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PassScannerScreen)),
    );
    final subscription = container.listen(
      attendancePageProvider('/master/attendance-summary'),
      (_, _) {},
    );
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.method == 'GET'), hasLength(1));
    await manualScan(tester, token);
    expect(adapter.requests.where((r) => r.method == 'GET'), hasLength(2));
    subscription.close();
  });

  testWidgets('camera stops when scanner tab is hidden', (tester) async {
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    late StateSetter changeTab;
    var visible = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                changeTab = setState;
                return TickerMode(
                  enabled: visible,
                  child: PassScannerScreen(
                    master: true,
                    cameraBuilder: (_) => const Text('Active test camera'),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сканировать камерой'));
    await tester.pumpAndSettle();
    expect(find.text('Active test camera'), findsOneWidget);
    changeTab(() => visible = false);
    await tester.pumpAndSettle();
    expect(find.text('Active test camera'), findsNothing);
    changeTab(() => visible = true);
    await tester.pumpAndSettle();
    expect(find.text('Active test camera'), findsNothing);
  });

  testWidgets('master records automatic arrival and departure', (tester) async {
    final adapter = ScanAdapter()..shiftState = 'WORKING';
    await mountScanner(tester, adapter, master: true);
    await manualScan(tester, token);
    expect(adapter.requests.single.path, '/master/shift-scans');
    expect(adapter.requests.single.data, {'qr_payload': token});
    expect(find.byType(SegmentedButton<String>), findsNothing);
    expect(find.text('Приход записан'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Следующий пропуск').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Следующий пропуск'));
    await tester.pumpAndSettle();
    adapter.shiftState = 'FINISHED';
    await manualScan(tester, token);
    expect(adapter.requests.last.data, {'qr_payload': token});
    expect(find.text('Уход записан'), findsOneWidget);
    expect(find.text('10 ч 16 мин'), findsOneWidget);
    expect(find.text('Липецк №1'), findsOneWidget);
    expect(find.text('Мастер Ерлан'), findsOneWidget);
    expect(find.text('31.10.2026, 08:47'), findsOneWidget);
    expect(find.text('31.10.2026, 19:03'), findsOneWidget);
  });

  testWidgets(
    'manual scan displays server identity and posts only opaque token',
    (tester) async {
      final adapter = ScanAdapter();
      await mountScanner(tester, adapter);
      expect(adapter.requests, isEmpty);
      await manualScan(tester, ' $token ');
      expect(adapter.requests.single.path, '/admin/pass-scans');
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.data, {'qr_payload': token});
      expect(find.text('Допуск разрешён'), findsOneWidget);
      expect(find.text('Асан Оразғали'), findsOneWidget);
      expect(find.text('Табельный номер: EMP-17'), findsOneWidget);
      expect(find.text('Каска × 1'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text(token), findsNothing);
    },
  );

  testWidgets('blocked response never displays allowed state', (tester) async {
    final adapter = ScanAdapter()..passStatus = 'BLOCKED';
    await mountScanner(tester, adapter);
    await manualScan(tester, token);
    expect(find.text('Допуск заблокирован'), findsOneWidget);
    expect(find.text('Допуск разрешён'), findsNothing);
  });

  for (final code in ['invalid_pass_token', 'pass_token_used']) {
    testWidgets('$code requires a new pass and never grants access', (
      tester,
    ) async {
      final adapter = ScanAdapter()
        ..status = 422
        ..errorCode = code;
      await mountScanner(tester, adapter);
      await manualScan(tester, token);
      expect(find.text('Допуск не подтверждён'), findsOneWidget);
      expect(
        find.textContaining('Попросите сотрудника обновить пропуск.'),
        findsOneWidget,
      );
      expect(find.text('Допуск разрешён'), findsNothing);
      expect(adapter.requests, hasLength(1));
    });
  }

  testWidgets(
    'camera duplicates and callbacks from previous runs are ignored',
    (tester) async {
      final adapter = ScanAdapter();
      ValueChanged<String>? emit;
      await mountScanner(
        tester,
        adapter,
        camera: (callback) {
          emit = callback;
          return const Text('Камера включена');
        },
      );
      await tester.tap(find.text('Сканировать камерой'));
      await tester.pumpAndSettle();
      final oldEmit = emit!;
      oldEmit(token);
      oldEmit(token);
      await tester.pumpAndSettle();
      expect(adapter.requests, hasLength(1));
      expect(find.text('Камера включена'), findsNothing);
      oldEmit(token);
      await tester.pumpAndSettle();
      expect(adapter.requests, hasLength(1));
      await tester.tap(find.text('Следующий пропуск'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сканировать камерой'));
      await tester.pumpAndSettle();
      oldEmit(token);
      await tester.pumpAndSettle();
      expect(adapter.requests, hasLength(1));
      emit!('next_$token');
      await tester.pumpAndSettle();
      expect(adapter.requests, hasLength(2));
    },
  );

  testWidgets('failed new scan clears prior success and does not auto retry', (
    tester,
  ) async {
    final adapter = ScanAdapter();
    await mountScanner(tester, adapter);
    await manualScan(tester, token);
    await tester.tap(find.text('Следующий пропуск'));
    await tester.pumpAndSettle();
    adapter.status = 503;
    adapter.errorCode = 'unavailable';
    await manualScan(tester, 'next_$token');
    expect(find.text('Допуск разрешён'), findsNothing);
    expect(find.text('Допуск не подтверждён'), findsOneWidget);
    expect(
      find.textContaining('прежний код мог быть уже использован'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 20));
    expect(adapter.requests, hasLength(2));
  });

  testWidgets('invalid input sends nothing and camera stops in background', (
    tester,
  ) async {
    final adapter = ScanAdapter();
    await mountScanner(
      tester,
      adapter,
      camera: (_) => const Text('Камера включена'),
    );
    await manualScan(tester, 'https://example.invalid/not-a-pass');
    expect(adapter.requests, isEmpty);
    await tester.tap(find.text('Сканировать камерой'));
    await tester.pumpAndSettle();
    expect(find.text('Камера включена'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    expect(find.text('Камера включена'), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Камера включена'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('result on a narrow phone has no overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mountScanner(tester, ScanAdapter());
    await manualScan(tester, token);
    await tester.scrollUntilVisible(
      find.text('Следующий пропуск'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
