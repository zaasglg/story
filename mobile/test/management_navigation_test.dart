import 'package:m1917/features/home/management_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m1917/features/auth/application/auth_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/home/management_panel_screen.dart';
import 'package:m1917/features/home/object_details_screen.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;
import 'boss_panel_test.dart' show BossAdapter;

class _SignedInBoss extends AuthController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
    id: 'signed-in-boss',
    phone: '+77718872002',
    role: UserRole.boss,
    status: 'ACTIVE',
    fullName: 'Ердаулет Тойбеков',
  );
}

void main() {
  testWidgets('home filter scopes real objects and uses current shift count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = BossAdapter();
    adapter.records['/boss/objects'] = [
      {'id': 'active', 'name': 'Активный объект', 'status': 'ACTIVE'},
      {'id': 'done', 'name': 'Готовый объект', 'status': 'COMPLETED'},
    ];
    await mount(
      tester,
      adapter,
      ProviderScope(
        overrides: [
          managementRecordProvider.overrideWith(
            (ref, path) async => {
              'today': {'working': 4},
              'date_to': '2026-11-04',
              'totals': {'arrived': 70},
            },
          ),
        ],
        child: const ManagementPanelScreen(role: UserRole.boss),
      ),
    );
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('70'), findsNothing);
    await tester.tap(find.byKey(const Key('home_object_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готовый объект').last);
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Активный объект'), findsNothing);
    expect(find.text('Готовый объект'), findsNWidgets(2));
    final completed = find.widgetWithText(ChoiceChip, 'Завершены · 1');
    await tester.ensureVisible(completed);
    await tester.tap(completed);
    await tester.pumpAndSettle();
    expect(find.text('Готовый объект'), findsNWidgets(2));
    expect(adapter.writes, isEmpty);
    await tester.tap(find.text('Готовый объект').last);
    await tester.pumpAndSettle();
    expect(find.byType(ObjectDetailsScreen), findsOneWidget);
    expect(
      tester
          .widget<ObjectDetailsScreen>(find.byType(ObjectDetailsScreen))
          .workObject['id'],
      'done',
    );
    expect(find.byKey(const ValueKey('object_detail_tab_3')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'overview shows the authenticated user instead of company heading',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        BossAdapter(),
        ProviderScope(
          overrides: [authControllerProvider.overrideWith(_SignedInBoss.new)],
          child: const ManagementPanelScreen(role: UserRole.boss),
        ),
      );
      expect(find.text('Ердаулет Тойбеков'), findsOneWidget);
      expect(find.text('Руководитель'), findsOneWidget);
      expect(find.text('ЕТ'), findsOneWidget);
      expect(find.text('Компанияны басқару'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('boss can open administrator management from More', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(
      tester,
      BossAdapter(),
      const ManagementPanelScreen(role: UserRole.boss),
    );
    await tester.tap(find.byKey(const Key('panel_open_drawer')));
    await tester.pumpAndSettle();
    final entry = find.widgetWithText(ListTile, 'Администраторы');
    await tester.scrollUntilVisible(
      entry,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('Добавить администратора'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final role in [UserRole.admin, UserRole.boss]) {
    testWidgets('${role.name} opens chat from bottom navigation', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        role == UserRole.boss ? BossAdapter() : PanelAdapter(),
        ManagementPanelScreen(role: role),
      );
      await tester.tap(find.widgetWithText(NavigationDestination, 'Чат'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        role == UserRole.admin ? 4 : 3,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'admin menu includes expenses and audit but hides bank accounts',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        PanelAdapter(),
        const ManagementPanelScreen(role: UserRole.admin),
      );
      await tester.tap(find.byIcon(LucideIcons.menu));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(ListTile, 'Расходы'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.widgetWithText(ListTile, 'Расходы'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Администраторы'), findsNothing);
      expect(find.text('Банковские счета компании'), findsNothing);
      expect(find.text('Личные банковские счета'), findsNothing);
      final audit = find.widgetWithText(ListTile, 'Действия администратора');
      await tester.scrollUntilVisible(
        audit,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(audit);
      await tester.pumpAndSettle();
      await tester.tap(audit);
      await tester.pumpAndSettle();
      expect(find.text('Записей пока нет'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  void size(WidgetTester tester, Size value) {
    tester.view.physicalSize = value;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'boss bottom navigation switches sections and opens remaining sections',
    (tester) async {
      size(tester, const Size(390, 844));
      await mount(
        tester,
        BossAdapter(),
        const ManagementPanelScreen(role: UserRole.boss),
      );
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byIcon(LucideIcons.menu), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'overview');
      await tester.tap(find.widgetWithText(NavigationDestination, 'Қаржы'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'finance');
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      await tester.tap(find.byIcon(LucideIcons.menu));
      await tester.pumpAndSettle();
      expect(find.text('Бөлімдер'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Шығындар'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Доходы'), findsNothing);
      Navigator.of(tester.element(find.byType(Drawer))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('finance_tab_expenses')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'expenses');
      expect(find.text('Бөлімдер'), findsNothing);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      expect(find.byKey(const Key('finance_expenses')), findsOneWidget);
      await tester.tap(find.byKey(const Key('finance_tab_revenues')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('finance_revenues')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'revenues');
      // Both operation tabs are mounted; opening a route must not collide
      // between their add-button Hero tags.
      final buttons = tester.widgetList<FloatingActionButton>(
        find.byType(FloatingActionButton, skipOffstage: false),
      );
      expect(
        buttons.map((button) => button.heroTag).toSet().length,
        buttons.length,
      );
      await tester.tap(find.byType(FloatingActionButton).hitTestable());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'open revenue form');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'close revenue form');
      await tester.tap(find.byKey(const Key('finance_tab_summary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('finance_filters')), findsOneWidget);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Шолу'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('overview_user_name')), findsOneWidget);
      expect(find.byKey(const Key('overview_open_profile')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('admin drawer scrolls on narrow screen and hides boss sections', (
    tester,
  ) async {
    size(tester, const Size(320, 640));
    await mount(
      tester,
      PanelAdapter(),
      const ManagementPanelScreen(role: UserRole.admin),
    );
    await tester.tap(find.byIcon(LucideIcons.menu));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(ListTile, 'Банковские счета компании'),
      findsNothing,
    );
    expect(
      find.widgetWithText(ListTile, 'Личные банковские счета'),
      findsNothing,
    );
    expect(find.widgetWithText(ListTile, 'Қаржы'), findsNothing);
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Қолдау').hitTestable(),
      250,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.widgetWithText(ListTile, 'Қолдау'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Қолдау'));
    await tester.pumpAndSettle();
    expect(find.text('Бөлімдер'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('boss can open private bank accounts on a narrow phone', (
    tester,
  ) async {
    size(tester, const Size(320, 640));
    await mount(
      tester,
      BossAdapter(),
      const ManagementPanelScreen(role: UserRole.boss),
    );
    await tester.tap(find.byIcon(LucideIcons.menu));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Личные банковские счета'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Личные банковские счета'));
    await tester.pumpAndSettle();
    expect(find.text('Личные банковские счета'), findsWidgets);
    expect(find.text('Бөлімдер'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide panel keeps sidebar instead of bottom navigation', (
    tester,
  ) async {
    size(tester, const Size(1280, 900));
    await mount(
      tester,
      BossAdapter(),
      const ManagementPanelScreen(role: UserRole.boss),
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Басшылық панелі'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'object stages filter real records and keep executive actions read-only',
    (tester) async {
      size(tester, const Size(390, 844));
      final adapter = BossAdapter();
      adapter.records['/boss/objects'] = [
        {
          'id': 'active',
          'name': 'Активный объект',
          'status': 'ACTIVE',
          'city_name': 'Курск',
        },
        {
          'id': 'planned',
          'name': 'Плановый объект',
          'status': 'PLANNED',
          'city_name': 'Липецк',
        },
      ];
      await mount(
        tester,
        adapter,
        const ManagementPanelScreen(role: UserRole.boss),
      );
      expect(find.text('Активный объект'), findsOneWidget);
      expect(find.text('Плановый объект'), findsNothing);
      final planned = find.widgetWithText(ChoiceChip, 'План · 1');
      await tester.ensureVisible(planned);
      await tester.pumpAndSettle();
      expect(tester.getSize(planned).height, greaterThanOrEqualTo(44));
      await tester.tap(planned);
      await tester.pumpAndSettle();
      expect(find.text('Плановый объект'), findsOneWidget);
      expect(find.text('Активный объект'), findsNothing);
      final paused = find.widgetWithText(ChoiceChip, 'Пауза · 0');
      await tester.ensureVisible(paused);
      await tester.pumpAndSettle();
      await tester.tap(paused);
      await tester.pumpAndSettle();
      expect(find.text('На этом этапе объектов нет'), findsOneWidget);
      expect(adapter.writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
