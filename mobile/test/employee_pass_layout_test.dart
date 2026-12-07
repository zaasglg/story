import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/core/widgets/employee_pass.dart';

void main() {
  for (final width in [320.0, 390.0, 600.0]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('pass fits width $width at text scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: EmployeePass(
                      data: {
                        'full_name': 'Оразғали Асан Амангелдіұлы',
                        'employee_id': '15487',
                        'iin': '900101300123',
                        'phone': '+7 901 123 45 67',
                        'city': 'Lipetsk',
                        'brigade': 'Бригада №2',
                        'rating': '4.8',
                        'valid_from': '2024-09-12',
                        'valid_until': '2031-10-18',
                      },
                      qr: ColoredBox(color: Colors.black),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('ИИН: 900101300123'), findsOneWidget);
        expect(find.text('12.09.2024'), findsOneWidget);
        expect(find.text('18.10.2031'), findsOneWidget);
      });
    }
  }
}
