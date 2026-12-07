import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/widgets/material_select_field.dart';
import 'package:m1917/app/design_tokens.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/management_repository.dart';
import 'package:m1917/features/home/worker_details_screen.dart';
import 'package:m1917/features/home/workers_directory_screen.dart';
import 'package:m1917/features/home/admin_form.dart';

import 'admin_panel_test.dart' as panel;

const workers = <Map<String, dynamic>>[
  {
    'id': 'one',
    'full_name': 'Асан Оразғали',
    'role': 'WORKER',
    'city': 'Kursk',
    'brigade_name': 'Бригада №2',
    'employee_id': 'DEMO-001',
  },
  {
    'id': 'two',
    'full_name': 'Ерлан Сейітов',
    'role': 'MASTER',
    'city': 'Lipetsk',
    'brigade_name': null,
    'employee_id': 'DEMO-002',
  },
];

void main() {
  testWidgets('admin can create and edit from the shared employee directory', (
    tester,
  ) async {
    await panel.mount(
      tester,
      panel.PanelAdapter(),
      const WorkersDirectoryScreen(manage: true),
    );
    await tester.tap(find.byKey(const Key('admin_create_worker')));
    await tester.pumpAndSettle();
    expect(find.byType(AdminForm), findsOneWidget);
    expect(
      tester.widget<AdminForm>(find.byType(AdminForm)).endpoint,
      '/admin/workers',
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Асан'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin_edit_worker')), findsOneWidget);
    expect(find.byKey(const Key('worker_detail_tab_bank')), findsNothing);
    await tester.tap(find.byKey(const Key('admin_edit_worker')));
    await tester.pumpAndSettle();
    final form = tester.widget<AdminForm>(find.byType(AdminForm));
    expect(form.endpoint, '/admin/workers/worker');
    expect(form.method, 'PATCH');
    expect(tester.takeException(), isNull);
  });
  Future<void> mount(
    WidgetTester tester, {
    List<Map<String, dynamic>> rows = workers,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider('/boss/workers')
              .overrideWith((ref) async => rows),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: WorkersDirectoryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('search and city filter combine and reset', (tester) async {
    await mount(tester);
    expect(
      tester.getSize(find.byKey(const Key('worker_avatar_one'))),
      const Size.square(AppSizes.employeeAvatar),
    );
    expect(find.byKey(const Key('worker_role_badge_one')), findsOneWidget);
    expect(find.byKey(const Key('worker_role_badge_two')), findsOneWidget);
    expect(find.text('Р'), findsOneWidget);
    expect(find.text('М'), findsOneWidget);
    expect(find.text('2 қызметкер · 2 қала'), findsOneWidget);
    expect(find.text('role'), findsNothing);
    expect(find.text('brigade name'), findsNothing);
    expect(find.textContaining('Шебер'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'demo-002');
    await tester.pumpAndSettle();
    expect(find.text('Ерлан Сейітов'), findsOneWidget);
    expect(find.text('Асан Оразғали'), findsNothing);
    await tester.tap(find.byKey(const Key('workers_filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MaterialSelectField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Курск').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workers_filters_apply')));
    await tester.pumpAndSettle();
    expect(find.text('Қызметкер табылмады'), findsOneWidget);
    await tester.tap(find.text('Сүзгіні тазалау'));
    await tester.pumpAndSettle();
    expect(find.text('Асан Оразғали'), findsOneWidget);
    expect(find.text('Ерлан Сейітов'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'бригада №2');
    await tester.pumpAndSettle();
    expect(find.text('Асан Оразғали'), findsOneWidget);
    expect(find.text('Ерлан Сейітов'), findsNothing);
  });

  testWidgets('object and brigade groups preserve separate tab filters', (
    tester,
  ) async {
    await mount(
      tester,
      rows: [
        {
          ...workers[0],
          'status': 'ACTIVE',
          'assignment': {
            'object_name': 'Объект А',
            'brigade_name': 'Бригада №2',
          },
        },
        {...workers[1], 'status': 'BLOCKED'},
      ],
    );
    await tester.tap(find.byKey(const Key('workers_tab_1')));
    await tester.pumpAndSettle();
    expect(find.text('Объект А · 1'), findsOneWidget);
    expect(find.text('Без объекта · 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('workers_filters')));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    expect(tester.getTopLeft(find.byType(Drawer)).dy, 0);
    expect(
      tester.getSize(find.byType(Drawer)).height,
      tester.view.physicalSize.height / tester.view.devicePixelRatio,
    );
    await tester.tap(find.byType(MaterialSelectField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Курск').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workers_filters_apply')));
    await tester.pumpAndSettle();
    expect(find.text('Без объекта · 1'), findsNothing);
    await tester.tap(find.byKey(const Key('workers_tab_2')));
    await tester.pumpAndSettle();
    expect(find.text('Без бригады · 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('workers_tab_1')));
    await tester.pumpAndSettle();
    expect(find.text('Без объекта · 1'), findsNothing);
    expect(find.text('Объект А · 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'long names and missing fields fit narrow screen with scaled text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await mount(
        tester,
        rows: [
          {
            'id': 'long',
            'full_name': 'Серікұлы Абдурахман Нұрмұхаммед',
            'role': 'WORKER',
            'employee_id': 'EMP-1234567890',
            'brigade_name': 'Құрылыс және монтаж жұмыстары бригадасы',
          },
        ],
      );
      expect(find.textContaining('Қала көрсетілмеген'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Серікұлы Абдурахман Нұрмұхаммед'));
      await tester.tap(find.text('Серікұлы Абдурахман Нұрмұхаммед'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkerDetailsScreen), findsOneWidget);
      expect(find.byKey(const Key('worker_details_screen')), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('EMP-1234567890'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('load failure can retry and empty response is explicit', (
    tester,
  ) async {
    var fails = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managementListProvider('/boss/workers').overrideWith((ref) async {
            if (fails) throw StateError('offline');
            return [];
          }),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: WorkersDirectoryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Қызметкерлерді жүктеу мүмкін болмады'), findsOneWidget);
    fails = false;
    await tester.tap(find.text('Қайталау'));
    await tester.pumpAndSettle();
    expect(find.text('Әзірге қызметкерлер жоқ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
