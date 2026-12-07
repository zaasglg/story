import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/home/role_home_screen.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/operations/work_screen.dart';

void main() {
  testWidgets(
    'switching sections preserves support draft and only visits pages lazily',
    (tester) async {
      var objectFetches = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            masterTeamProvider.overrideWith((ref) async => []),
            masterObjectsProvider.overrideWith((ref) async {
              objectFetches++;
              return [];
            }),
            workDaysProvider('/me/support-tickets')
                .overrideWith((ref) async => []),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const RoleHomeScreen(expectedRole: UserRole.master),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(objectFetches, 0);
      await tester.tap(find.text('Тағы'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('role_drawer_section_5')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('role_drawer_section_5')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'UNSENT DRAFT');
      await tester.tap(find.text('Объекты'));
      await tester.pumpAndSettle();
      expect(objectFetches, 1);
      expect(find.text('UNSENT DRAFT'), findsNothing);
      await tester.tap(find.text('Тағы'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('role_drawer_section_5')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('role_drawer_section_5')));
      await tester.pumpAndSettle();
      expect(find.text('UNSENT DRAFT'), findsOneWidget);
    },
  );
}
