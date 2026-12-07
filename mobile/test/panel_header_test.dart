import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/features/home/management_panel_screen.dart';

void main() {
  testWidgets(
    'header keeps title clear and exposes logout in the profile menu',
    (tester) async {
      var loggedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: PanelHeader(
              title: 'Обзор',
              roleLabel: 'Администратор',
              compact: true,
              onLogout: () => loggedOut = true,
            ),
          ),
        ),
      );
      expect(find.text('Обзор'), findsOneWidget);
      expect(find.text('Администратор'), findsNothing);
      expect(find.text('Выйти'), findsNothing);
      expect(find.byTooltip('Уведомления'), findsOneWidget);
      await tester.tap(find.byTooltip('Профиль'));
      await tester.pumpAndSettle();
      expect(find.text('Администратор'), findsOneWidget);
      expect(find.text('Профиль и безопасность'), findsOneWidget);
      expect(loggedOut, isFalse);
      await tester.tap(find.text('Выйти'));
      await tester.pumpAndSettle();
      expect(loggedOut, isTrue);
    },
  );

  testWidgets('header and profile menu fit narrow phone with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Scaffold(
          body: PanelHeader(
            title: 'Сводка посещаемости',
            roleLabel: 'Руководитель',
            compact: true,
            onLogout: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Профиль'));
    await tester.pumpAndSettle();
    expect(find.text('Профиль и безопасность'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
