import 'package:m1917/features/auth/application/auth_controller.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/widgets/employee_photo.dart';
import 'package:m1917/features/home/boss_objects_screen.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

import 'object_map_fixture.dart';

class _CaptureUser extends AuthController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
    id: 'boss',
    phone: '+77718872002',
    role: UserRole.boss,
    status: 'ACTIVE',
    fullName: 'Ердаулет Тойбеков',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in const [
      ('Manrope', 'assets/fonts/manrope/Manrope-Variable.ttf'),
      ('RobotoFlex', 'assets/fonts/roboto_flex/RobotoFlex-Variable.ttf'),
      (
        'packages/lucide_icons_flutter/Lucide',
        'packages/lucide_icons_flutter/assets/lucide.ttf',
      ),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final entry in const [
    ('cities_phone', Size(390, 844)),
    ('cities_desktop', Size(1440, 1000)),
    ('cities_small', Size(320, 740)),
    ('cities_scaled', Size(320, 932)),
    ('map_error_phone', Size(390, 844)),
    ('selected_object_phone', Size(390, 956)),
    ('selected_workers_phone', Size(390, 844)),
    ('selected_workers_scaled', Size(320, 932)),
  ]) {
    testWidgets('render ${entry.$1}', (tester) async {
      tester.view.physicalSize = entry.$2;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_CaptureUser.new),
            managementRecordProvider.overrideWith(
              (ref, path) async => {
                "totals": <String, dynamic>{},
                "today": <String, dynamic>{},
                "daily": [],
                "objects": [],
              },
            ),
            objectMapTileProvider.overrideWithValue(FixtureMapTiles()),
            objectCityMapProvider.overrideWith((ref) async {
              if (entry.$1.startsWith('map_error')) {
                throw StateError('offline fixture');
              }
              return objectMapFixture;
            }),
            managementListProvider.overrideWith((ref, path) async {
              if (path == '/boss/workers') {
                return [
                  {'full_name': 'Данияр Касымов', 'employee_id': 'EMP-003', 'position': 'Монтажник', 'assignment': {'object_id': 'residential'}},
                  {'full_name': 'Руслан Ахметов', 'employee_id': 'EMP-006', 'position': 'Бетонщик', 'assignment': {'object_id': 'residential'}},
                ];
              }
              if (path == '/boss/objects') {
                return objectMapObjects;
              }
              if (path == '/cities') {
                return [
                  for (final name in ['Липецк', 'Курск', 'Воронеж'])
                    {
                      'id': name == 'Липецк'
                          ? 'lipetsk'
                          : name == 'Курск'
                          ? 'kursk'
                          : 'voronezh',
                      'name': name,
                    },
                ];
              }
              if (path.startsWith('/boss/finance/object/')) {
                return [{'currency': 'RUB', 'approved_revenue': '300000.00', 'approved_expenses': '25000.00', 'net_profit': '275000.00'}];
              }
              return [];
            }),
            managementPageProvider.overrideWith((ref, path) async {
              final city = Uri.parse(path).queryParameters['city_id'];
              final items = objectMapObjects
                  .where(
                    (item) =>
                        (city == null || item['city_id'] == city) &&
                        '${item['name']}'.toLowerCase().contains(
                          (Uri.parse(path).queryParameters['q'] ?? '')
                              .toLowerCase(),
                        ),
                  )
                  .toList();
              return ManagementPage.fromJson({
                'items': items,
                'total': items.length,
                'sorts': ['date', 'name'],
                'statuses': ['ACTIVE', 'PLANNED'],
                'has_city': true,
              });
            }),
            employeePhotoProvider.overrideWith(
              (ref, path) async => File(
                '../backend/src/backend/demo_assets/objects/${path.split('/').last}.png',
              ).readAsBytesSync(),
            ),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: buildAppTheme(),
              debugShowCheckedModeBanner: false,
              locale: const Locale('ru'),
              supportedLocales: const [Locale('ru')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                    entry.$1.contains('scaled') ? 1.6 : 1,
                  ),
                ),
                child: child!,
              ),
              home: const ManagementPanelScreen(role: UserRole.boss),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (entry.$2.width < 900) {
        await tester.tap(find.byKey(const Key('panel_open_drawer')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('drawer_section_2')));
      } else {
        await tester.tap(find.widgetWithText(ListTile, 'Объекты'));
      }
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      if (entry.$1.startsWith('selected')) {
        await tester.tap(find.byKey(const ValueKey('object_pin_residential')));
        await tester.pumpAndSettle();
        if (entry.$1.contains('workers')) {
          await tester.tap(find.byKey(const ValueKey('object_detail_tab_2')));
          await tester.pumpAndSettle();
        }
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        await Directory('design/object_map').create(recursive: true);
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/object_map/${entry.$1}.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
