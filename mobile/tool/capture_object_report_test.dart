// Render a read-only local snapshot from /tmp/oraz-object-report-preview.json.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/boss_object_finance_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

void main() {
  testWidgets('render actual object month report', (tester) async {
    final data = jsonDecode(
      File('/tmp/oraz-object-report-preview.json').readAsStringSync(),
    ) as Map;
    final object = Map<String, dynamic>.from(data['object'] as Map);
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
          objectFinanceMonthsProvider('${object['id']}').overrideWith(
            (ref) async => (data['months'] as List)
                .map((m) => DateTime.parse(m as String))
                .toList(),
          ),
          managementListProvider.overrideWith((ref, path) async {
            final month = Uri.parse(path).queryParameters['date_from'];
            return ((data['reports'] as Map)[month] as List? ?? [])
                .cast<Map<String, dynamic>>();
          }),
        ],
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: BossObjectFinanceScreen(workObject: object),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('design/material3_refined/boss_object_finance_phone.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    expect(tester.takeException(), isNull);
  });
}
