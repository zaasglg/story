import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/boss_equipment_screen.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';

import 'admin_panel_test.dart' show mount;
import 'boss_panel_test.dart' show BossAdapter;

class EquipmentAdapter extends BossAdapter {
  EquipmentAdapter() {
    records['/boss/equipment'] = [
      {
        'id': 'helmet',
        'name': 'Защитная каска',
        'serial_number': 'EQ-002',
        'available_quantity': 10,
        'photo_url': '/equipment-photos/helmet',
      },
      {
        'id': 'laser',
        'name': 'Лазерный уровень',
        'serial_number': 'EQ-003',
        'available_quantity': 0,
        'photo_url': null,
      },
      {
        'id': 'drill',
        'name': 'Перфоратор',
        'serial_number': 'EQ-001',
        'available_quantity': 9,
        'photo_url': null,
      },
      {
        'id': 'driver',
        'name': 'Шуруповёрт',
        'serial_number': 'EQ-004',
        'available_quantity': 9,
        'photo_url': null,
      },
    ];
  }
  bool fail = false;
  final photos = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.path.startsWith('/equipment-photos/')) {
      photos.add(options.path);
      return ResponseBody.fromBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScLbtAAAAABJRU5ErkJggg==',
        ),
        200,
      );
    }
    if (fail && options.path == '/boss/equipment') {
      return ResponseBody.fromString(
        '{}',
        503,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  testWidgets('photos replace technical URLs and details stay read-only', (
    tester,
  ) async {
    final adapter = EquipmentAdapter();
    await mount(tester, adapter, const BossEquipmentScreen());
    expect(find.text('Защитная каска'), findsOneWidget);
    expect(find.text('10 шт.'), findsOneWidget);
    expect(find.textContaining('photo url'), findsNothing);
    expect(find.textContaining('/equipment-photos/'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    expect(adapter.photos, contains('/equipment-photos/helmet'));
    await tester.tap(find.text('Защитная каска'));
    await tester.pumpAndSettle();
    expect(find.text('Серийный номер'), findsOneWidget);
    expect(find.text('EQ-002'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('Изменить'), findsNothing);
    expect(find.text('Архивировать'), findsNothing);
    expect(adapter.writes, isEmpty);
  });
  testWidgets('stock filters use actual quantities', (tester) async {
    await mount(tester, EquipmentAdapter(), const BossEquipmentScreen());
    await tester.tap(find.byKey(const ValueKey('equipment-filter-available')));
    await tester.pumpAndSettle();
    expect(find.text('Лазерный уровень'), findsNothing);
    expect(find.text('Защитная каска'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('equipment-filter-unavailable')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Лазерный уровень'), findsOneWidget);
    expect(find.text('0 шт.'), findsOneWidget);
    expect(find.text('Защитная каска'), findsNothing);
  });
  testWidgets('search matches serial numbers, case and Russian ё', (
    tester,
  ) async {
    await mount(tester, EquipmentAdapter(), const BossEquipmentScreen());
    final search = find.byKey(const ValueKey('equipment-search'));
    await tester.enterText(search, 'eq-003');
    await tester.pumpAndSettle();
    expect(find.text('Лазерный уровень'), findsOneWidget);
    expect(find.text('Защитная каска'), findsNothing);
    await tester.enterText(search, 'ШУРУПОВЕРТ');
    await tester.pumpAndSettle();
    expect(find.text('Шуруповёрт'), findsOneWidget);
    await tester.enterText(search, 'отсутствует');
    await tester.pumpAndSettle();
    expect(find.text('Оборудование не найдено'), findsOneWidget);
    await tester.tap(find.text('Сбросить поиск и фильтры'));
    await tester.pumpAndSettle();
    expect(find.text('Защитная каска'), findsOneWidget);
  });
  testWidgets('empty catalogue and retry state have clear messages', (
    tester,
  ) async {
    final adapter = EquipmentAdapter()..fail = true;
    await mount(tester, adapter, const BossEquipmentScreen());
    expect(find.text('Не удалось загрузить оборудование'), findsOneWidget);
    adapter.fail = false;
    adapter.records['/boss/equipment'] = [];
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Оборудование пока не добавлено'), findsOneWidget);
  });
  testWidgets('long names and large text fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = EquipmentAdapter();
    adapter.records['/boss/equipment']!.first['name'] =
        'Профессиональная аккумуляторная дрель с комплектом насадок';
    await mount(
      tester,
      adapter,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.6)),
          child: const BossEquipmentScreen(),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.byKey(const ValueKey('equipment-filter-unavailable')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('boss equipment navigation opens the photo catalogue', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(
      tester,
      EquipmentAdapter(),
      const ManagementPanelScreen(role: UserRole.boss),
    );
    await tester.tap(find.widgetWithText(NavigationDestination, 'Тағы'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Жабдық').hitTestable(),
      200,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Жабдық'));
    await tester.pumpAndSettle();
    expect(find.byType(BossEquipmentScreen), findsOneWidget);
    expect(find.text('Защитная каска'), findsOneWidget);
    expect(find.textContaining('photo url'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
