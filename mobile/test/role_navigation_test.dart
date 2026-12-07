import 'package:m1917/features/operations/pass_rating_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/home/role_home_screen.dart';
import 'package:m1917/features/home/management_panel_screen.dart'
    show PanelHeader;
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';
import 'package:m1917/features/operations/work_screen.dart';
import 'package:m1917/features/home/worker_dashboard.dart';
import 'package:m1917/features/operations/attendance_screen.dart';

void main() {
  for (final role in [UserRole.worker, UserRole.master]) {
    testWidgets(
      '${role.name} uses bottom navigation and more sections on a narrow screen',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accessDataProvider('/workers/me/pass').overrideWith(
                (ref) async => {
                  'full_name': 'Мастер Тест',
                  'role': 'MASTER',
                  'status': 'BLOCKED',
                },
              ),
              attendancePageProvider.overrideWith(
                (ref, path) async => {
                  'items': <Map<String, dynamic>>[],
                  'total': 0,
                  'arrived': 0,
                  'scheduled': 0,
                  'hours': 0,
                  'counts': <String, dynamic>{},
                },
              ),
              workerDashboardProvider.overrideWith(
                (ref) async => {
                  'server_time': '2026-10-30T08:00:00+03:00',
                  'utc_offset_minutes': 180,
                  'work_date': '2026-10-30',
                  'state': 'NONE',
                  'hours': 0,
                  'm3': 0,
                },
              ),
              ownProfileProvider.overrideWith(
                (ref) async => const WorkerSummary(
                  id: 'one',
                  fullName: 'Асан Оразғали',
                  city: null,
                  brigadeName: null,
                ),
              ),
              masterTeamProvider.overrideWith(
                (ref) async => const [
                  WorkerSummary(
                    id: 'team-worker',
                    fullName: 'Руслан Ахметов',
                    city: 'Lipetsk',
                    brigadeName: 'Бригада №1',
                  ),
                ],
              ),
              ownBrigadeProvider.overrideWith(
                (ref) async => const [
                  WorkerSummary(
                    id: 'one',
                    fullName: 'Коллега из моей бригады',
                    city: null,
                    brigadeName: 'Бригада №1',
                    isSelf: true,
                  ),
                ],
              ),
              masterObjectsProvider.overrideWith((ref) async => []),
              workDaysProvider('/workers/me/work-days')
                  .overrideWith((ref) async => []),
            ],
            child: MaterialApp(
              theme: buildAppTheme(),
              home: RoleHomeScreen(expectedRole: role),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TabBar), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(
          tester.widget<PanelHeader>(find.byType(PanelHeader)).dark,
          isTrue,
        );
        Future<void> openMore() async {
          await tester.tap(find.byKey(const Key('panel_open_drawer')));
          await tester.pumpAndSettle();
          expect(find.byType(Drawer), findsOneWidget);
          expect(find.byType(BottomSheet), findsNothing);
        }

        if (role == UserRole.master) {
          expect(find.text('Сканировать QR'), findsNothing);
          expect(find.text('QR-сканер'), findsWidgets);
          await tester.tap(find.text('Состав бригады'));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('master_team_search')), findsOneWidget);
          expect(find.text('Руслан Ахметов'), findsOneWidget);
          await tester.enterText(
            find.byKey(const Key('master_team_search')),
            'Нет такого имени',
          );
          await tester.pumpAndSettle();
          expect(find.text('Руслан Ахметов'), findsNothing);
          await tester.enterText(
            find.byKey(const Key('master_team_search')),
            'Руслан',
          );
          await tester.pumpAndSettle();
          expect(find.text('Руслан Ахметов'), findsOneWidget);
        }
        final destination = role == UserRole.worker ? 'Жұмыс' : 'Объекты';
        await tester.tap(find.text(destination));
        await tester.pumpAndSettle();
        expect(find.text(destination), findsNWidgets(2));
        await openMore();
        if (role == UserRole.master) {
          expect(find.text('QR-сканер'), findsWidgets);
          expect(find.text('Сканировать QR'), findsNothing);
        }
        expect(find.text('Шұғыл байланыс: 112'), findsOneWidget);
        if (role == UserRole.worker) {
          expect(find.text('Қызметкерлер'), findsNothing);
          await tester.tap(find.text('Менің бригадам'));
          await tester.pumpAndSettle();
          expect(find.text('Коллега из моей бригады'), findsOneWidget);
          expect(find.text('Вы'), findsOneWidget);
          await openMore();
        }
        final section = role == UserRole.worker ? 'Рейтинг' : 'Поддержка';
        await tester.ensureVisible(find.text(section));
        if (role == UserRole.master) {
          await tester.scrollUntilVisible(
            find.text('Мой пропуск'),
            180,
            scrollable: find
                .descendant(
                  of: find.byType(Drawer),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.tap(find.text('Мой пропуск'));
          await tester.pumpAndSettle();
          expect(find.byType(PassRatingScreen), findsOneWidget);
          expect(find.text('Мастер Тест'), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
