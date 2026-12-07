// Visual preview with test data; does not contact or modify the backend.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/home/role_home_screen.dart';
import 'package:m1917/features/home/worker_dashboard.dart';
import 'package:m1917/features/home/worker_salary_account.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';

void main() {
  testWidgets('capture worker profile', (tester) async {
    final key = GlobalKey();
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
          ownSalaryAccountProvider.overrideWith(
            (ref) async => {
              'bank_name': 'Kaspi bank',
              'iban': 'KZ86125KZT5004100100',
              'account_holder': 'Нұрлан Әбілов',
            },
          ),
          workerDashboardProvider.overrideWith(
            (ref) async => {
              'server_time': '2026-11-01T15:01:00+05:00',
              'utc_offset_minutes': 300,
              'hours': '0',
              'm3': '0',
              'state': 'NONE',
              'work_date': '2026-11-01',
            },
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
            home: const RoleHomeScreen(expectedRole: UserRole.worker),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Профиль'));
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final shot = await boundary.toImage(pixelRatio: 2);
      final data = await shot.toByteData(format: ui.ImageByteFormat.png);
      await File('design/material3_refined/worker_profile_phone.png')
          .writeAsBytes(data!.buffer.asUint8List());
      shot.dispose();
    });
    await tester.ensureVisible(find.text('Показать'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final shot = await boundary.toImage(pixelRatio: 2);
      final data = await shot.toByteData(format: ui.ImageByteFormat.png);
      await File('design/material3_refined/worker_profile_bank_phone.png')
          .writeAsBytes(data!.buffer.asUint8List());
      shot.dispose();
    });
    expect(tester.takeException(), isNull);
  });
}
