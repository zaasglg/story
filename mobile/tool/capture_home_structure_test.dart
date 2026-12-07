import 'package:lucide_icons_flutter/lucide_icons.dart';

// Render the actual Flutter screens using a sanitized local development API snapshot.
// Run: flutter test tool/capture_reference_design_test.dart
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
import 'package:m1917/features/auth/application/auth_controller.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

import 'package:m1917/features/auth/presentation/login_screen.dart';
import 'package:m1917/features/home/role_home_screen.dart';
import 'package:m1917/features/home/worker_dashboard.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';
import 'package:m1917/core/widgets/finance_summary.dart';

class _CaptureBoss extends AuthController {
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
      ('RobotoFlex', 'assets/fonts/roboto_flex/RobotoFlex-Variable.ttf'),
      ('Manrope', 'assets/fonts/manrope/Manrope-Variable.ttf'),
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
    ('profile_menu_phone', Size(390, 844), false),
    ('drawer_phone', Size(390, 844), false),
    ('drawer_phone_scaled', Size(320, 932), false),
    ('dashboard_phone', Size(440, 956), false),
    ('dashboard_full_phone', Size(440, 2600), false),
    ('dashboard_phone_small', Size(320, 844), false),
    ('dashboard_phone_scaled', Size(320, 932), false),
    ('employees_phone', Size(390, 844), true),
    ('employees_phone_small', Size(320, 844), true),
    ('employees_phone_scaled', Size(320, 844), true),
    ('admin_dashboard_phone_scaled', Size(320, 932), false),
    ('dashboard_tablet', Size(800, 1000), false),
    ('admin_tariffs_phone', Size(390, 844), false),
    ('admin_tariff_sheet_phone', Size(390, 844), false),
    ('admin_employees_phone', Size(390, 844), true),
    ('admin_actions_phone', Size(390, 844), true),
    ('admin_dashboard_phone', Size(440, 956), false),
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
            authControllerProvider.overrideWith(_CaptureBoss.new),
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
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                    entry.$1.endsWith('scaled') ? 1.6 : 1,
                  ),
                ),
                child: child!,
              ),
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
      if (entry.$1 == 'profile_menu_phone') {
        await tester.tap(find.byKey(const Key('panel_profile_menu')));
        await tester.pumpAndSettle();
      }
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
        if (entry.$1.startsWith('boss_')) {
          final details = find
              .descendant(
                of: find.byKey(const Key('boss_operations_details')),
                matching: find.byType(ListTile),
              )
              .first;
          await tester.ensureVisible(details);
          await tester.pumpAndSettle();
          await tester.tap(details);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.text('Динамика работ'));
        await tester.pumpAndSettle();
      }
      if (entry.$1.startsWith('drawer_')) {
        await tester.tap(find.byIcon(LucideIcons.menu).first);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        await Directory('design/home_structure').create(recursive: true);
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/home_structure/${entry.$1}.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
  for (final entry in const [
    ('login_phone', Size(440, 956)),
    ('login_desktop', Size(1440, 1000)),
    ('login_phone_small', Size(320, 568)),
    ('worker_phone', Size(440, 956)),
    ('worker_desktop', Size(1440, 1000)),
    ('finance_phone', Size(440, 956)),
    ('finance_phone_scaled', Size(320, 932)),
    ('payroll_phone_scaled', Size(320, 932)),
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
            ownProfileProvider.overrideWith(
              (ref) async => const WorkerSummary(
                id: 'worker',
                fullName: 'Нұрлан Әбілов',
                city: 'Воронеж',
                brigadeName: 'Бригада №3',
                objectName: 'Бизнес-центр Центральный',
                employeeId: 'WORKER-001',
                phone: '+77000000004',
              ),
            ),
            workerDashboardProvider.overrideWith(
              (ref) async => {
                'server_time': '2026-11-03T10:47:00+05:00',
                'utc_offset_minutes': 300,
                'hours': '3.2',
                'm3': '12.5',
                'state': 'WORKING',
                'check_in': '2026-11-03T05:00:00Z',
                'planned_hours': '8',
                'work_date': '2026-11-03',
              },
            ),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildAppTheme(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                    entry.$1.endsWith('scaled') ? 1.6 : 1,
                  ),
                ),
                child: child!,
              ),
              locale: const Locale('ru'),
              supportedLocales: const [Locale('ru'), Locale('kk')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: entry.$1.startsWith('login')
                  ? const LoginScreen()
                  : entry.$1.startsWith('worker')
                  ? const RoleHomeScreen(expectedRole: UserRole.worker)
                  : Scaffold(
                      appBar: AppBar(
                        title: Text(
                          entry.$1.startsWith('payroll')
                              ? 'Мои начисления'
                              : 'Финансы компании',
                        ),
                      ),
                      body: ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          if (entry.$1.startsWith('payroll'))
                            const PayrollSummary(
                              row: {
                                'currency': 'KZT',
                                'remaining': '-124999.50',
                                'salary': '1125000.25',
                                'bonus': '10000.50',
                                'penalty': '1000.00',
                                'advance': '500000.25',
                                'payment': '759000.00',
                                'monthly_pay': '1134000.75',
                              },
                            )
                          else
                            CompanyFinanceSummary(
                              row: Map<String, dynamic>.from(
                                (snapshot['/boss/finance'] as List).first
                                    as Map,
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        await Directory('design/home_structure').create(recursive: true);
        final shot = await boundary.toImage(pixelRatio: 2);
        final data = await shot.toByteData(format: ui.ImageByteFormat.png);
        await File('design/home_structure/${entry.$1}.png')
            .writeAsBytes(data!.buffer.asUint8List());
        shot.dispose();
      });
    });
  }
}
