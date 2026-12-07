import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/operations/pass_rating_screen.dart';

void main() {
  testWidgets('cancelled rating event stays visible and is labelled', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accessDataProvider.overrideWith(
            (ref, path) async => {
              'rating': '5.0',
              'history': [
                {
                  'event_date': '2026-10-01',
                  'reason': 'Synthetic absence',
                  'delta': '-0.1',
                  'reversed': true,
                },
                {
                  'event_date': '2026-10-01',
                  'reason': 'Synthetic correction',
                  'delta': '0.1',
                },
              ],
            },
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: PassRatingScreen(isPass: false)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ваш рейтинг'), findsOneWidget);
    expect(find.text('Отличный рейтинг'), findsOneWidget);
    expect(find.text('Как считается рейтинг'), findsOneWidget);
    expect(find.text('Почему рейтинг изменился'), findsOneWidget);
    expect(find.text('Отменено'), findsOneWidget);
    expect(find.textContaining('Synthetic absence'), findsOneWidget);
    expect(find.textContaining('Synthetic correction'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
