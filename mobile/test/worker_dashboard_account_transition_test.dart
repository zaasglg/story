import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/account_scope.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/home/worker_dashboard.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';

import 'session_storage_test.dart' show SessionAdapter, jsonResponse;

void main() {
  testWidgets(
    'dashboard can mount while account-bound workforce caches refresh',
    (tester) async {
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: MemoryTokenStorage(),
      );
      addTearDown(client.dispose);
      client.dio.httpClientAdapter = SessionAdapter(
        (request) async => jsonResponse(
          request.path.endsWith('/brigade')
              ? []
              : {
                  'id': 'new',
                  'full_name': 'Новый сотрудник',
                  'phone': '+77000000000',
                },
          200,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          workerDashboardProvider.overrideWith(
            (ref) async => {
              'server_time': '2026-11-06T10:00:00+05:00',
              'work_date': '2026-11-06',
              'utc_offset_minutes': 300,
              'state': 'NONE',
              'hours': '0',
              'm3': '0',
            },
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(ownBrigadeProvider, (_, _) {});
      addTearDown(subscription.close);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SizedBox.shrink()),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(ownBrigadeProvider).hasValue, isTrue);
      container.read(accountScopeProvider.notifier).reset();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: WorkerDashboard(
                onWork: () {},
                onCalendar: () {},
                onPass: () {},
                onChat: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Новый сотрудник'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
