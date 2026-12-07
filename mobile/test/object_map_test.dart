import 'package:m1917/features/home/object_details_screen.dart';

import 'package:m1917/core/widgets/record_card.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/boss_objects_screen.dart';

import '../tool/object_map_fixture.dart';
import 'admin_panel_test.dart' show PanelAdapter, mount;

void main() {
  test(
    'pins use each saved object coordinate and never infer a city position',
    () {
      final points = objectPoints([
        {...objectMapObjects[0], 'id': 'first', 'city_id': 'same'},
        {...objectMapObjects[1], 'id': 'second', 'city_id': 'same'},
        {'id': 'missing', 'city_name': 'Воронеж'},
        {'id': 'invalid', 'latitude': 91, 'longitude': 39},
        {'id': 'nan', 'latitude': double.nan, 'longitude': 39},
      ]);
      expect(points.keys, ['first', 'second']);
      expect(points['first']!.latitude, 51.672);
      expect(points['second']!.latitude, 52.609);
    },
  );

  testWidgets(
    'offline map leaves actual object catalogue and creation usable',
    (tester) async {
      final adapter = PanelAdapter();
      adapter.records['/boss/objects'] = objectMapObjects;
      adapter.records['/admin/objects'] = objectMapObjects;
      await mount(
        tester,
        adapter,
        ProviderScope(
          overrides: [
            objectCityMapProvider.overrideWith(
              (ref) async => throw StateError('offline'),
            ),
          ],
          child: const BossObjectsScreen(),
        ),
      );
      expect(find.textContaining('Карта недоступна'), findsOneWidget);
      expect(find.text('Бизнес-центр Центральный'), findsOneWidget);
      expect(find.text('Объекты по городам'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'ЖК Северный');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(
        find.widgetWithText(RecordCard, 'ЖК Северный'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(AdminResourceScreen),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.scrollUntilVisible(
        find.widgetWithText(RecordCard, 'ЖК Северный'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(AdminResourceScreen),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(find.widgetWithText(RecordCard, 'ЖК Северный'), findsOneWidget);
      expect(find.text('Бизнес-центр Центральный'), findsNothing);
      expect(find.byType(BackButton), findsNothing);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('Добавить: Объекты'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('object pin directly opens the actual object page', (
    tester,
  ) async {
    final adapter = PanelAdapter();
    adapter.records['/boss/objects'] = objectMapObjects;
    adapter.records['/admin/objects'] = objectMapObjects;
    await mount(
      tester,
      adapter,
      ProviderScope(
        overrides: [
          objectCityMapProvider.overrideWith((ref) async => objectMapFixture),
          objectMapTileProvider.overrideWithValue(FixtureMapTiles()),
        ],
        child: const BossObjectsScreen(),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('object_pin_residential')));
    await tester.pumpAndSettle();
    expect(find.byType(ObjectDetailsScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byKey(const ValueKey('object_detail_tab_0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
