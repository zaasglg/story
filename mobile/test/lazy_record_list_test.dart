import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/core/widgets/lazy_record_list.dart';

void main() {
  testWidgets(
    'large lists build rows near viewport and reveal the footer last',
    (tester) async {
      final built = <int>{};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LazyRecordList(
              itemCount: 100,
              header: const [Text('Заголовок')],
              footer: const [Text('Конец списка')],
              itemBuilder: (_, index) {
                built.add(index);
                return SizedBox(height: 80, child: Text('Запись $index'));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Заголовок'), findsOneWidget);
      expect(built.length, lessThan(20));
      expect(find.text('Запись 99'), findsNothing);
      expect(find.text('Конец списка'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Конец списка'),
        500,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      expect(find.text('Запись 99'), findsOneWidget);
      expect(find.text('Конец списка'), findsOneWidget);
    },
  );
}
