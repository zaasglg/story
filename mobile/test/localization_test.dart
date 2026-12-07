import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/localization/app_locale.dart';
import 'package:m1917/core/localization/language_button.dart';
import 'package:m1917/core/localization/localized_widgets.dart';
import 'package:m1917/core/localization/translations.dart';

class MemoryLocaleStorage implements LocaleStorage {
  MemoryLocaleStorage([this.code]);
  String? code;
  final users = <String, String>{};
  @override
  Future<String?> read([String? userId]) async =>
      userId == null ? code : users[userId];
  @override
  Future<void> write(String value, [String? userId]) async {
    if (userId == null) {
      code = value;
    } else {
      users[userId] = value;
    }
  }
}

void main() {
  test(
    'new accounts start in Russian independently of previous users',
    () async {
      final storage = MemoryLocaleStorage('kk');
      final container = ProviderContainer(
        overrides: [localeStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);
      final controller = container.read(appLocaleProvider.notifier);
      await controller.bindUser('first');
      expect(container.read(appLocaleProvider).languageCode, 'ru');
      await controller.select('kk');
      await controller.bindUser('second');
      expect(container.read(appLocaleProvider).languageCode, 'ru');
      await controller.bindUser('first');
      expect(container.read(appLocaleProvider).languageCode, 'kk');
    },
  );
  test(
    'new installation starts in Russian and saved language is restored',
    () async {
      final storage = MemoryLocaleStorage();
      final container = ProviderContainer(
        overrides: [localeStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);
      expect(container.read(appLocaleProvider).languageCode, 'ru');
      await container.read(appLocaleProvider.notifier).select('kk');
      expect(container.read(appLocaleProvider).languageCode, 'kk');
      expect(storage.code, 'kk');
      final restored = ProviderContainer(
        overrides: [localeStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(restored.dispose);
      restored.read(appLocaleProvider);
      await Future<void>.delayed(Duration.zero);
      expect(restored.read(appLocaleProvider).languageCode, 'kk');
    },
  );

  test('translations preserve server values and handle dynamic labels', () {
    expect(translate('Менің профилім', 'ru'), 'Мой профиль');
    expect(translate('Начисления', 'kk'), 'Есептеулер');
    expect(translate('Октябрь 2026', 'kk'), 'Қазан 2026');
    expect(translate('9 қызметкер · 3 қала', 'ru'), '9 сотрудников · 3 города');
    expect(translate('Асан Оразғали', 'ru'), 'Асан Оразғали');
    expect(translate('DEMO-001', 'kk'), 'DEMO-001');
    expect(translate('Көлем енгізу', 'ru'), 'Ввод объёма');
    expect(translate('Ввод объёма', 'kk'), 'Көлем енгізу');
    expect(translate('Нәтижелер', 'ru'), 'Результаты');
    expect(translate('Смены', 'kk'), 'Сменалар');
    expect(translate('Сохранить', 'kk'), 'Сақтау');
    expect(translate('Последние записи', 'kk'), 'Соңғы жазбалар');
    expect(translate('Әзірге жазба жоқ', 'ru'), 'Записей пока нет');
  });

  testWidgets('language selection translates visible content immediately', (
    tester,
  ) async {
    final storage = MemoryLocaleStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [localeStorageProvider.overrideWithValue(storage)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            locale: ref.watch(appLocaleProvider),
            supportedLocales: const [Locale('ru'), Locale('kk')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const Scaffold(
              body: Column(
                children: [LanguageButton(), AppText('Менің профилім')],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Мой профиль'), findsOneWidget);
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Қазақша'));
    await tester.pumpAndSettle();
    expect(find.text('Менің профилім'), findsOneWidget);
    expect(storage.code, 'kk');
  });
}
