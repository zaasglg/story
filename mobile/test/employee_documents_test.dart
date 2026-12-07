import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/localization/localized_widgets.dart';
import 'package:m1917/features/operations/documents_screen.dart';
import 'package:m1917/features/operations/work_screen.dart';
import 'package:m1917/features/home/management_repository.dart';

void main() {
  testWidgets(
    'employee documents fit narrow screens with a readable dark header',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workDaysProvider('/admin/documents?worker_user_id=worker')
                .overrideWith((ref) async => []),
            managementListProvider('/admin/document-owners')
                .overrideWith((ref) async => []),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.4)),
              child: child!,
            ),
            home: const DocumentsPage(
              admin: true,
              ownerId: 'worker',
              ownerName: 'Yerdaulet',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final title = tester.widget<AppText>(
        find.widgetWithText(AppText, 'Документы сотрудника'),
      );
      expect(title.style?.color, AppColors.onNavigation);
      expect(find.text('Yerdaulet'), findsOneWidget);
      expect(find.text('Файлов: 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('own documents upload has no employee selector', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/me/documents').overrideWith((ref) async => []),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const DocumentsPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Документов пока нет'), findsOneWidget);
    await tester.tap(find.byKey(const Key('upload_employee_document')));
    await tester.pumpAndSettle();
    expect(find.text('Сотрудник'), findsNothing);
    expect(find.text('Тип документа'), findsOneWidget);
    expect(find.text('Выбрать файл'), findsOneWidget);
    await tester.ensureVisible(find.text('Загрузить документ'));
    await tester.tap(find.text('Загрузить документ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('выберите файл'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin can select all document owners', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/admin/documents').overrideWith((ref) async => []),
          managementListProvider('/admin/document-owners').overrideWith(
            (ref) async => [
              {'id': 'master', 'full_name': 'Мастер Асан', 'role': 'MASTER'},
              {'id': 'boss', 'full_name': 'Руководитель', 'role': 'BOSS'},
            ],
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const DocumentsPage(admin: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('upload_employee_document')));
    await tester.pumpAndSettle();
    expect(find.text('Сотрудник'), findsOneWidget);
    await tester.tap(find.text('Сотрудник'));
    await tester.pumpAndSettle();
    expect(find.text('Мастер Асан'), findsWidgets);
    expect(find.text('Руководитель'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('document upload sends matching content types', () {
    expect(documentMime('passport.PDF'), 'application/pdf');
    expect(documentMime('medical.png'), 'image/png');
    expect(documentMime('passport.jpg'), 'image/jpeg');
    expect(documentMime('passport.webp'), 'image/webp');
  });
}
