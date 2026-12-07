import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/work_authorization_summary.dart';

void main() {
  test('authorization status includes both boundary dates and prioritizes revocation', () {
    final record = <String, dynamic>{
      'valid_from': '2026-11-01',
      'valid_until': '2026-11-06',
    };
    expect(
      authorizationStatus(record, now: DateTime(2026, 11, 1)),
      'Действует',
    );
    expect(
      authorizationStatus(record, now: DateTime(2026, 11, 6, 23)),
      'Действует',
    );
    expect(authorizationStatus(record, now: DateTime(2026, 11, 7)), 'Истекло');
    expect(
      authorizationStatus(record, now: DateTime(2026, 10, 31)),
      'Ещё не началось',
    );
    expect(
      authorizationStatus({
        ...record,
        'revoked_at': '2026-11-02',
      }, now: DateTime(2026, 11, 3)),
      'Отозвано',
    );
  });

  testWidgets('authorization dates remain readable on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: WorkAuthorizationSummary(
              record: {'valid_from': '2026-01-01', 'valid_until': '2030-12-31'},
            ),
          ),
        ),
      ),
    );
    expect(find.text('01.01.2026'), findsOneWidget);
    expect(find.text('31.12.2030'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
