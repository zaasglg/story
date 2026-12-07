import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/operations/pass_rating_screen.dart';
import 'package:m1917/features/operations/worker_pass_card.dart';

Map<String, dynamic> pass({bool active = true, bool expired = false}) => {
  'full_name': 'Оразғали Асан',
  'employee_id': 'WORKER-001',
  'photo_url': null,
  'phone': '+77000000004',
  'city': 'Lipetsk',
  'brigade': 'Бригада №1',
  'object_name': 'ЖК Северный',
  'rating': '4.8',
  'valid_from': '2026-10-01',
  'valid_until': '2026-12-31',
  'status': active ? 'ACTIVE' : 'BLOCKED',
  'issued_equipment': [],
  'expires_at': DateTime.now()
      .add(Duration(minutes: expired ? -1 : 2))
      .toUtc()
      .toIso8601String(),
  'qr_payload': 'one-time-token',
  'qr_png_base64': 'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAE0lEQVR4nGP8//8/AwMDEwMYAAAkBgMBXaJOiAAAAABJRU5ErkJggg==',
};

Widget app(Widget child) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru'), Locale('kk')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'pass identifies worker and refreshes enlarged QR; revoked access hides it',
    (tester) async {
      tester.view.physicalSize = const Size(320, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var active = true;
      var reads = 0;
      final provider = accessDataProvider('/workers/me/pass');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            provider.overrideWith((ref) async {
              reads++;
              return pass(active: active);
            }),
          ],
          child: app(const PassRatingScreen(isPass: true)),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PassRatingScreen)),
      );
      expect(find.text('Оразғали Асан'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('Липецк'), findsOneWidget);
      expect(find.text('WORKER-001'), findsOneWidget);
      await tester.ensureVisible(find.text('Увеличить QR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Увеличить QR'));
      await tester.pumpAndSettle();
      expect(find.text('QR-код пропуска'), findsOneWidget);
      expect(reads, greaterThanOrEqualTo(2));
      expect(find.byType(PassQrImage), findsOneWidget);
      active = false;
      container.invalidate(provider);
      await tester.pumpAndSettle();
      expect(find.byType(PassQrImage), findsNothing);
      expect(
        find.text(
          'Нужно действующее разрешение на работу. Обратитесь к администратору.',
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('master pass uses the same card and shows master role', (
    tester,
  ) async {
    final data = {...pass(), 'role': 'MASTER', 'iin': '900101300123'};
    await tester.pumpWidget(
      ProviderScope(
        child: app(
          ListView(
            children: [
              WorkerPassCard(
                data: data,
                onEnlarge: () {},
                onRefresh: () {},
                onCopy: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Мастер'), findsOneWidget);
    expect(find.text('ИИН: 900101300123'), findsOneWidget);
    expect(find.byType(PassQrImage), findsOneWidget);
    expect(find.text('Банк шоты'), findsNothing);
    expect(find.text('Жабдықтар'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('expired QR is never rendered on the card', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: app(
          ListView(
            children: [
              WorkerPassCard(
                data: pass(expired: true),
                onEnlarge: () {},
                onRefresh: () {},
                onCopy: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Обновите QR-код'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });
}
