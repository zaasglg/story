import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/core/storage/account_scope.dart';
import 'package:m1917/features/auth/application/auth_controller.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';

import 'auth_test.dart' show FakeAuthRepository;
import 'session_storage_test.dart' show SessionAdapter, jsonResponse;

const firstUser = AuthUser(
  id: 'first',
  phone: '+77000000001',
  role: UserRole.worker,
  status: 'ACTIVE',
);
const secondUser = AuthUser(
  id: 'second',
  phone: '+77000000002',
  role: UserRole.worker,
  status: 'ACTIVE',
);

void main() {
  for (final status in [200, 401]) {
    test(
      'late refresh $status cannot overwrite or invalidate a different account',
      () async {
        final started = Completer<void>();
        final reply = Completer<ResponseBody>();
        final storage = MemoryTokenStorage()
          ..value = AuthTokens(
            accessToken: 'first-access',
            refreshToken: 'first-refresh',
          );
        final repository = FakeAuthRepository(firstUser);
        final refresh = Dio()
          ..httpClientAdapter = SessionAdapter((_) {
            started.complete();
            return reply.future;
          });
        late ProviderContainer container;
        final client = ApiClient(
          baseUrl: 'https://test.invalid',
          tokenStorage: storage,
          refreshClient: refresh,
          accountScope: () => container.read(accountScopeProvider),
        );
        addTearDown(client.dispose);
        client.dio.httpClientAdapter = SessionAdapter(
          (_) async => jsonResponse({}, 401),
        );
        container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(repository),
            apiClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.future);
        final request = expectLater(
          client.dio.get<dynamic>('/workers/me'),
          throwsA(isA<DioException>()),
        );
        await started.future;
        await storage.write(
          AuthTokens(
            accessToken: 'second-access',
            refreshToken: 'second-refresh',
          ),
        );
        repository.user = secondUser;
        await container
            .read(authControllerProvider.notifier)
            .login(phone: secondUser.phone, password: 'dummy');
        reply.complete(
          jsonResponse({
            'access_token': 'first-rotated',
            'refresh_token': 'first-rotated-refresh',
          }, status),
        );
        await request;
        expect((await storage.read())!.accessToken, 'second-access');
        expect(container.read(authControllerProvider).value!.id, 'second');
      },
    );
  }

  test('a rejected retried access token also expires the UI session', () async {
    final storage = MemoryTokenStorage()
      ..value = AuthTokens(accessToken: 'expired', refreshToken: 'refresh');
    final refresh = Dio()
      ..httpClientAdapter = SessionAdapter(
        (_) async => jsonResponse({
          'access_token': 'rotated-access',
          'refresh_token': 'rotated-refresh',
        }, 200),
      );
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: storage,
      refreshClient: refresh,
    );
    addTearDown(client.dispose);
    client.dio.httpClientAdapter = SessionAdapter(
      (_) async => jsonResponse({}, 401),
    );
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(firstUser)),
        apiClientProvider.overrideWithValue(client),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
    await expectLater(
      client.dio.get<dynamic>('/workers/me'),
      throwsA(isA<DioException>()),
    );
    expect(await storage.read(), isNull);
    expect(container.read(authControllerProvider).value, isNull);
  });
  test(
    'profile cache cannot survive logout and another account login',
    () async {
      final repository = FakeAuthRepository(firstUser);
      var fetches = 0;
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: MemoryTokenStorage(),
      );
      addTearDown(client.dispose);
      client.dio.httpClientAdapter = SessionAdapter((request) async {
        fetches++;
        return jsonResponse({
          'id': repository.user!.id,
          'full_name': repository.user!.id,
          'phone': repository.user!.phone,
        }, 200);
      });
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          apiClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);
      expect((await container.read(ownProfileProvider.future)).id, 'first');
      final stableRepository = container.read(workforceRepositoryProvider);
      await container.read(authControllerProvider.notifier).logout();
      repository.user = secondUser;
      await container
          .read(authControllerProvider.notifier)
          .login(phone: secondUser.phone, password: 'dummy');
      expect((await container.read(ownProfileProvider.future)).id, 'second');
      expect(
        identical(
          container.read(workforceRepositoryProvider),
          stableRepository,
        ),
        isTrue,
      );
      expect(fetches, 2);
    },
  );

  for (final status in [401, 403, 503]) {
    test(
      'refresh $status handles session invalidation without signing out on outages',
      () async {
        final storage = MemoryTokenStorage()
          ..value = AuthTokens(accessToken: 'expired', refreshToken: 'refresh');
        final refresh = Dio()
          ..httpClientAdapter = SessionAdapter(
            (_) async => jsonResponse({}, status),
          );
        final client = ApiClient(
          baseUrl: 'https://test.invalid',
          tokenStorage: storage,
          refreshClient: refresh,
        );
        addTearDown(client.dispose);
        client.dio.httpClientAdapter = SessionAdapter(
          (_) async => jsonResponse({}, 401),
        );
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(firstUser),
            ),
            apiClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.future);
        await expectLater(
          client.dio.get<dynamic>('/workers/me'),
          throwsA(isA<DioException>()),
        );
        if (status == 503) {
          expect(await storage.read(), isNotNull);
          expect(container.read(authControllerProvider).value!.id, 'first');
        } else {
          expect(await storage.read(), isNull);
          expect(container.read(authControllerProvider).value, isNull);
        }
      },
    );
  }
}
