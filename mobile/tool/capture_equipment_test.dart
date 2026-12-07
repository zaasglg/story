// Run after exporting /tmp/oraz-equipment-preview.json from the local catalogue.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/widgets/employee_photo.dart';
import 'package:m1917/features/home/boss_equipment_screen.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

void main() {
  testWidgets('render equipment catalogue and details', (tester) async {
    final snapshot = jsonDecode(
      File('/tmp/oraz-equipment-preview.json').readAsStringSync(),
    ) as Map;
    final items = (snapshot['items'] as List).cast<Map<String, dynamic>>();
    final photos = snapshot['photos'] as Map;
    for (final font in const [
      ('RobotoFlex', 'assets/fonts/roboto_flex/RobotoFlex-Variable.ttf'),
      (
        'packages/lucide_icons_flutter/Lucide',
        'packages/lucide_icons_flutter/assets/lucide.ttf',
      ),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider('/boss/equipment')
              .overrideWith((ref) async => items),
          for (final photo in photos.entries)
            employeePhotoProvider(
              photo.key as String,
            ).overrideWith((ref) async => base64Decode(photo.value as String)),
        ],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    PanelHeader(
                      title: 'Оборудование',
                      roleLabel: 'Руководитель',
                      compact: true,
                      onLogout: () {},
                    ),
                    const Expanded(child: BossEquipmentScreen()),
                  ],
                ),
              ),
              bottomNavigationBar: PanelBottomBar(
                selectedIndex: 3,
                onSelected: (_) {},
                destinations: const [
                  NavigationDestination(
                    icon: Icon(LucideIcons.layoutGrid),
                    label: 'Обзор',
                  ),
                  NavigationDestination(
                    icon: Icon(LucideIcons.users),
                    label: 'Сотрудники',
                  ),
                  NavigationDestination(
                    icon: Icon(LucideIcons.wallet),
                    label: 'Финансы',
                  ),
                  NavigationDestination(
                    icon: Icon(LucideIcons.ellipsis),
                    label: 'Ещё',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    for (final name in [
      'boss_equipment_phone',
      'boss_equipment_details_phone',
    ]) {
      if (name.contains('details')) {
        await tester.tap(find.text(items.first['name'] as String));
        await tester.pumpAndSettle();
      }
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/material3_refined/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    }
  });
}
