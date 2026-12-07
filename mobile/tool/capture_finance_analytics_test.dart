import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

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
  final snapshot = jsonDecode(
    File('design/crm_navy/capture_data.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final entry in const [
    ('finance_phone', Size(390, 844)),
    ('finance_loss_phone', Size(390, 1100)),
    ('finance_desktop', Size(1440, 1000)),
    ('finance_phone_small', Size(320, 844)),
    ('finance_phone_scaled', Size(320, 932)),
    ('filters_phone', Size(390, 844)),
    ('filters_phone_scaled', Size(320, 932)),
    ('cities_phone', Size(390, 844)),
    ('objects_phone', Size(390, 844)),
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
            managementListProvider.overrideWith((ref, path) async {
              final uri = Uri.parse(path);
              if (uri.path == '/boss/finance' &&
                  entry.$1.contains('loss') &&
                  uri.queryParameters['date_from'] == null) {
                return [
                  {
                    'currency': 'RUB',
                    'approved_revenue': '250000.50',
                    'approved_expenses': '410000.75',
                    'net_profit': '-160000.25',
                  },
                ];
              }
              if (uri.path == '/boss/finance' &&
                  uri.queryParameters['date_from'] != null) {
                // Synthetic visual fixture only. Production always requests real API totals.
                final month = DateTime.parse(uri.queryParameters['date_from']!)
                    .month;
                final revenue = 120000 + month * 19000;
                final expense = entry.$1.contains('loss') && month.isOdd
                    ? revenue + 80000
                    : 90000 + month * 11000;
                return [
                  {
                    'currency': 'RUB',
                    'approved_revenue': '$revenue.50',
                    'approved_expenses': '$expense.25',
                    'net_profit': revenue >= expense
                        ? '${revenue - expense}.25'
                        : '-${expense - revenue - 1}.75',
                  },
                ];
              }
              return (snapshot[uri.path] as List? ?? [])
                  .cast<Map<String, dynamic>>();
            }),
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
      if (entry.$2.width >= 900) {
        await tester.tap(find.widgetWithText(ListTile, 'Финансы').first);
      } else {
        await tester.tap(find.byType(NavigationDestination).at(2));
      }
      await tester.pumpAndSettle();
      if (entry.$1.startsWith('filters')) {
        await tester.tap(find.byKey(const Key('finance_filters')));
        await tester.pumpAndSettle();
      }
      if (entry.$1.startsWith('cities')) {
        await tester.tap(find.byKey(const ValueKey('finance_tab_1')));
        await tester.pumpAndSettle();
      }
      if (entry.$1.startsWith('objects')) {
        await tester.tap(find.byKey(const ValueKey('finance_tab_2')));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        await Directory('design/finance_analytics').create(recursive: true);
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/finance_analytics/${entry.$1}.png')
            .writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
