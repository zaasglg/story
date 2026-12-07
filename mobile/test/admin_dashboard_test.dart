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
import 'package:m1917/features/home/operational_dashboard.dart';

Map<String, dynamic> dashboardFixture(int days) => {
  'date_from': '2026-10-01',
  'date_to': '2026-10-30',
  'generated_at': '2026-10-30T10:00:00Z',
  'active_workers': 12,
  'active_objects': 3,
  'needs_correction': 0,
  'totals': {'worked_minutes': 616, 'arrived': 1, 'approved_volume_m3': '12.5'},
  'today': {'total': 0, 'arrived': 0},
  'daily': List.generate(
    days,
    (i) => {
      'date': DateTime(2026, 10, i + 1).toIso8601String().substring(0, 10),
      'worked_minutes': i == 0 ? 616 : 0,
      'arrived': i == 0 ? 1 : 0,
      'approved_volume_m3': i == 0 ? '12.5' : '0',
    },
  ),
  'objects': [
    {
      'id': 'object',
      'name': 'ЖК Северный',
      'worked_minutes': 616,
      'arrived': 1,
      'approved_volume_m3': '12.5',
    },
  ],
};

class ReportAdapter implements HttpClientAdapter {
  final periods = <String>[];
  final paths = <String>[];
  bool fail = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.uri.path);
    final days = options.uri.queryParameters['days'] ?? '30';
    periods.add(days);
    return ResponseBody.fromString(
      jsonEncode(dashboardFixture(int.parse(days))),
      fail ? 503 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> mountReport(
  WidgetTester tester,
  ReportAdapter adapter, {
  ValueChanged<String>? onOpen,
  bool isBoss = false,
  double scale = 1,
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 844);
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
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: OperationalDashboard(isBoss: isBoss, onOpen: onOpen ?? (_) {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('boss uses read-only report and switches periods', (
    tester,
  ) async {
    final adapter = ReportAdapter();
    String? opened;
    await mountReport(
      tester,
      adapter,
      isBoss: true,
      onOpen: (path) => opened = path,
    );
    expect(adapter.paths.single, endsWith('/boss/dashboard'));
    expect(find.text('10 ч 16 мин'), findsWidgets);
    await tester.tap(find.text('Рабочее время'));
    expect(opened, isNull);
    await tester.tap(find.text('Объекты: 3'));
    expect(opened, '/boss/objects');
    await tester.tap(find.text('7 дней'));
    await tester.pumpAndSettle();
    expect(adapter.periods, ['30', '7']);
    expect(
      adapter.paths.every((path) => path.endsWith('/boss/dashboard')),
      isTrue,
    );
    expect(find.text('QR-сканер'), findsNothing);
    expect(find.text('Открыть табель'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'real API totals are shown, period changes refetch, KPI opens attendance',
    (tester) async {
      final adapter = ReportAdapter();
      String? opened;
      await mountReport(tester, adapter, onOpen: (value) => opened = value);
      expect(adapter.periods, ['30']);
      expect(find.text('10 ч 16 мин'), findsWidgets);
      expect(find.text('Активных сотрудников: 12'), findsOneWidget);
      await tester.tap(find.text('Рабочее время'));
      expect(opened, '/admin/attendance');
      await tester.tap(find.text('7 дней'));
      await tester.pumpAndSettle();
      expect(adapter.periods, ['30', '7']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'chart changes metrics and selected day without another API call',
    (tester) async {
      final adapter = ReportAdapter();
      await mountReport(tester, adapter);
      await tester.scrollUntilVisible(
        find.text('Выходы').hitTestable(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Выходы'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Следующий день').hitTestable(),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Следующий день'));
      await tester.pumpAndSettle();
      expect(find.text('02.10'), findsOneWidget);
      expect(adapter.periods, ['30']);
    },
  );

  testWidgets(
    'failed refresh shows error rather than zero or stale report values',
    (tester) async {
      final adapter = ReportAdapter();
      await mountReport(tester, adapter);
      adapter.fail = true;
      await tester.tap(find.byTooltip('Обновить'));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить отчёт'), findsOneWidget);
      expect(find.text('10 ч 16 мин'), findsNothing);
      expect(find.text('Быстрые действия'), findsOneWidget);
    },
  );

  testWidgets('reports fit a narrow phone with enlarged text', (tester) async {
    await mountReport(tester, ReportAdapter(), width: 320, scale: 1.5);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('По объектам'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
