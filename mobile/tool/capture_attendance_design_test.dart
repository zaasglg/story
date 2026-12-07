// Visual fixtures for the arrival/departure scenario; no production data writes.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/operations/attendance_summary.dart';
import 'package:m1917/features/operations/shift_scan_result_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in const [
      ('RobotoFlex', 'assets/fonts/roboto_flex/RobotoFlex-Variable.ttf'),
      (
        'packages/lucide_icons_flutter/Lucide',
        'packages/lucide_icons_flutter/assets/lucide.ttf',
      ),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });

  for (final name in [
    'shift_arrival_phone',
    'shift_departure_phone',
    'attendance_summary_phone',
  ]) {
    testWidgets('render $name', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      final summary = name == 'attendance_summary_phone';
      final finished = name == 'shift_departure_phone';
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              appBar: AppBar(
                title: Text(summary ? 'Посещаемость' : 'Учёт смен по QR'),
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: summary
                    ? const AttendanceSummary(
                        data: {
                          'total': 12,
                          'scheduled': 12,
                          'arrived': 11,
                          'hours': '81.47',
                          'worked_minutes': 4888,
                          'counts': {
                            'WORKING': 3,
                            'FINISHED': 8,
                            'ABSENT': 1,
                            'NOT_ARRIVED': 0,
                          },
                        },
                      )
                    : ShiftScanResultCard(
                        data: {
                          'state': finished ? 'FINISHED' : 'WORKING',
                          'full_name': 'Оразғали Асан',
                          'employee_id': 'EMP-017',
                          'object_name': 'Липецк №1',
                          'brigade_name': 'Бригада №1',
                          'actor_name': 'Ерлан Сейітов',
                          'check_in': '2026-09-24T08:47:00+03:00',
                          if (finished)
                            'check_out': '2026-09-24T19:03:00+03:00',
                          'recorded_at': finished
                              ? '2026-09-24T19:03:00+03:00'
                              : '2026-09-24T08:47:00+03:00',
                          'hours': finished ? '10.27' : '0.00',
                          'worked_minutes': finished ? 616 : 0,
                        },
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
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/material3_refined/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
