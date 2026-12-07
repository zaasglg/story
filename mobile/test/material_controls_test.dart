import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/widgets/material_month_selector.dart';
import 'package:m1917/core/widgets/material_select_field.dart';

void main() {
  testWidgets('Material dropdown validates and saves the selected value', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Form(
            key: form,
            child: MaterialSelectField<String>(
              decoration: const InputDecoration(labelText: 'Бригада'),
              items: const [
                DropdownMenuItem(value: 'one', child: Text('Бригада №1')),
                DropdownMenuItem(value: 'two', child: Text('Бригада №2')),
              ],
              onChanged: (value) => selected = value,
              validator: (value) => value == null ? 'Выберите бригаду' : null,
            ),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Выберите бригаду'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Бригада №2').last);
    await tester.pumpAndSettle();
    expect(selected, 'two');
    expect(form.currentState!.validate(), isTrue);
  });

  testWidgets('month changes apply on confirmation and cancel keeps period', (
    tester,
  ) async {
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: MaterialMonthSelector(
            value: DateTime(2026, 1),
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );
    Future<void> pickFebruary() async {
      await tester.tap(find.byKey(const ValueKey('month-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<int>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Февраль').last);
      await tester.pumpAndSettle();
    }

    await pickFebruary();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await pickFebruary();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(selected, DateTime(2026, 2));
    expect(tester.takeException(), isNull);
  });
}
