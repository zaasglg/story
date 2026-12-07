// Render the actual Flutter screens using a sanitized local development API snapshot.
// Run: flutter test tool/capture_crm_design_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in const [
      ('RobotoFlex', 'assets/fonts/roboto_flex/RobotoFlex-Variable.ttf'),
      (
        'packages/lucide_icons_flutter/Lucide',
        'packages/lucide_icons_flutter/assets/lucide.ttf',
      ),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      final loader = FontLoader(font.$1)..addFont(rootBundle.load(font.$2));
      await loader.load();
    }
  });
  final snapshot = jsonDecode(
    File('design/crm_navy/capture_data.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final reports = jsonDecode(
    File('design/material3_refined/admin_report_data.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final tariffs = (jsonDecode(
    File('design/material3_refined/tariff_preview_data.json')
        .readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>();
  for (final entry in const [
    ('dashboard_phone', Size(390, 844), false),
    ('employees_phone', Size(390, 844), true),
    ('admin_tariffs_phone', Size(390, 844), false),
    ('admin_tariff_sheet_phone', Size(390, 844), false),
    ('admin_employees_phone', Size(390, 844), true),
    ('admin_actions_phone', Size(390, 844), true),
    ('admin_dashboard_phone', Size(390, 844), false),
    ('boss_dashboard_chart_phone', Size(390, 844), false),
    ('admin_dashboard_chart_phone', Size(390, 844), false),
    ('admin_dashboard_desktop', Size(1440, 1000), false),
    ('dashboard_desktop', Size(1440, 1000), false),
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
            managementRecordProvider.overrideWith((ref, path) async {
              if (path.contains('/catalog/')) {
                final worker =
                    (path.contains('/tariffs/')
                            ? tariffs
                            : (snapshot['/boss/workers'] as List))
                        .cast<Map<String, dynamic>>()
                        .firstWhere(
                          (w) =>
                              '${w['id']}' == Uri.parse(path).pathSegments.last,
                        );
                return {'item': worker, 'labels': <String, String>{}};
              }
              return Map<String, dynamic>.from(
                reports[Uri.parse(path).queryParameters['days'] ?? '30'] as Map,
              );
            }),
            if (entry.$1.startsWith('admin_'))
              managementPageProvider.overrideWith((ref, path) async {
                final workers = path.contains('/tariffs')
                    ? tariffs
                    : (snapshot['/boss/workers'] as List)
                          .cast<Map<String, dynamic>>();
                return ManagementPage.fromJson({
                  'items': workers,
                  'total': workers.length,
                  'sorts': ['date', 'name', 'status'],
                  'statuses': ['ACTIVE', 'BLOCKED'],
                  'has_city': true,
                });
              }),
            for (final row in snapshot.entries)
              managementListProvider(row.key).overrideWith(
                (ref) async => (row.value as List).cast<Map<String, dynamic>>(),
              ),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildAppTheme(),
              locale: const Locale('ru'),
              supportedLocales: const [Locale('ru'), Locale('kk')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: ManagementPanelScreen(
                role: entry.$1.startsWith('admin_')
                    ? UserRole.admin
                    : UserRole.boss,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (entry.$1.contains('tariff')) {
        await tester.tap(find.byType(NavigationDestination).last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Тарифы'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Тарифы'));
        await tester.pumpAndSettle();
        if (entry.$1 == 'admin_tariff_sheet_phone') {
          await tester.tap(find.byType(ListTile).first);
          await tester.pumpAndSettle();
        }
      }
      if (entry.$3) {
        await tester.tap(find.byType(NavigationDestination).at(1));
        await tester.pumpAndSettle();
      }
      if (entry.$1 == 'admin_actions_phone') {
        await tester.tap(find.byType(ListTile).first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Действия').first);
        await tester.pumpAndSettle();
      }
      if (entry.$1.endsWith('dashboard_chart_phone')) {
        await tester.ensureVisible(find.text('Динамика работ'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        await Directory('design/material3_refined').create(recursive: true);
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/material3_refined/${entry.$1}.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
