import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';

class DelayedSecureStorage extends FlutterSecureStorage {
  final firstWrite = Completer<void>();
  final keys = <String>[];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    keys.add(key);
    if (keys.length == 1) await firstWrite.future;
  }
}

class BrokenTokenStorage implements TokenStorage {
  @override
  Future<AuthTokens?> read() async => throw StateError('Storage unavailable');
  @override
  Future<void> clear() async => throw StateError('Storage unavailable');
  @override
  Future<void> write(AuthTokens tokens) async =>
      throw StateError('Storage unavailable');
}

class PublicAuthAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('{}', 202);
  @override
  void close({bool force = false}) {}
}

class SessionAdapter implements HttpClientAdapter {
  SessionAdapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) => respond(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(Object value, int status) => ResponseBody.fromString(
  jsonEncode(value),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

const sessionUser = {
  'id': 'worker-id',
  'phone': '+77071234567',
  'role': 'WORKER',
  'status': 'ACTIVE',
};

void main() {
  test(
    'login persists tokens and a fresh repository restores the user',
    () async {
      final storage = MemoryTokenStorage();
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: storage,
      );
      client.dio.httpClientAdapter = SessionAdapter((request) async {
        if (request.path == '/auth/login') {
          return jsonResponse({
            'access_token': 'access',
            'refresh_token': 'refresh',
            'user': sessionUser,
          }, 200);
        }
        expect(request.headers['Authorization'], 'Bearer access');
        return jsonResponse(sessionUser, 200);
      });
      final repository = ApiAuthRepository(client, storage);
      await repository.login(
        phone: '+77071234567',
        password: 'test',
        deviceName: 'test',
      );
      expect(
        (await ApiAuthRepository(client, storage).restoreSession())?.id,
        'worker-id',
      );
      client.dio.close();
    },
  );

  test(
    'temporary restore failure preserves tokens and retry succeeds',
    () async {
      final storage = MemoryTokenStorage();
      await storage.write(
        const AuthTokens(accessToken: 'access', refreshToken: 'refresh'),
      );
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: storage,
      );
      var offline = true;
      client.dio.httpClientAdapter = SessionAdapter((request) async {
        if (offline) {
          throw DioException(
            requestOptions: request,
            type: DioExceptionType.connectionError,
          );
        }
        return jsonResponse(sessionUser, 200);
      });
      final repository = ApiAuthRepository(client, storage);
      await expectLater(
        repository.restoreSession(),
        throwsA(isA<DioException>()),
      );
      expect((await storage.read())?.refreshToken, 'refresh');
      offline = false;
      expect((await repository.restoreSession())?.id, 'worker-id');
      client.dio.close();
    },
  );

  test(
    'refresh transport failure completes the request without deleting session',
    () async {
      final storage = MemoryTokenStorage();
      await storage.write(
        const AuthTokens(accessToken: 'old', refreshToken: 'refresh'),
      );
      final refresh = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      refresh.httpClientAdapter = SessionAdapter(
        (request) async => throw DioException(
          requestOptions: request,
          type: DioExceptionType.connectionTimeout,
        ),
      );
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: storage,
        refreshClient: refresh,
      );
      client.dio.httpClientAdapter = SessionAdapter(
        (_) async => jsonResponse({}, 401),
      );
      await expectLater(
        ApiAuthRepository(
          client,
          storage,
        ).restoreSession().timeout(const Duration(seconds: 2)),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionTimeout,
          ),
        ),
      );
      expect((await storage.read())?.refreshToken, 'refresh');
      client.dio.close();
      refresh.close();
    },
  );

  test('revoked refresh token clears session and returns to login', () async {
    final storage = MemoryTokenStorage();
    await storage.write(
      const AuthTokens(accessToken: 'old', refreshToken: 'revoked'),
    );
    final refresh = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
    refresh.httpClientAdapter = SessionAdapter(
      (_) async => jsonResponse({}, 401),
    );
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: storage,
      refreshClient: refresh,
    );
    client.dio.httpClientAdapter = SessionAdapter(
      (_) async => jsonResponse({}, 401),
    );
    expect(await ApiAuthRepository(client, storage).restoreSession(), isNull);
    expect(await storage.read(), isNull);
    client.dio.close();
    refresh.close();
  });

  test(
    'expired access token rotates refresh token and restores user',
    () async {
      final storage = MemoryTokenStorage();
      await storage.write(
        const AuthTokens(accessToken: 'old', refreshToken: 'refresh'),
      );
      final refresh = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      refresh.httpClientAdapter = SessionAdapter(
        (_) async => jsonResponse({
          'access_token': 'new',
          'refresh_token': 'rotated',
        }, 200),
      );
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: storage,
        refreshClient: refresh,
      );
      client.dio.httpClientAdapter = SessionAdapter(
        (request) async => request.headers['Authorization'] == 'Bearer new'
            ? jsonResponse(sessionUser, 200)
            : jsonResponse({}, 401),
      );
      expect(
        (await ApiAuthRepository(client, storage).restoreSession())?.id,
        'worker-id',
      );
      expect((await storage.read())?.refreshToken, 'rotated');
      client.dio.close();
      refresh.close();
    },
  );
  test(
    'secure token writes wait for first encryption key initialization',
    () async {
      final underlying = DelayedSecureStorage();
      final storage = SecureTokenStorage(underlying);
      final writing = storage.write(
        const AuthTokens(accessToken: 'access', refreshToken: 'refresh'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(underlying.keys, ['m1917_access_token']);
      underlying.firstWrite.complete();
      await writing;
      expect(underlying.keys, ['m1917_access_token', 'm1917_refresh_token']);
    },
  );

  test('storage failures reject API requests instead of hanging', () async {
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: BrokenTokenStorage(),
    );
    await expectLater(
      client.dio.get<void>('/me').timeout(const Duration(seconds: 2)),
      throwsA(isA<DioException>()),
    );
    client.dio.close();
  });

  test(
    'public login does not depend on reading broken token storage',
    () async {
      final storage = BrokenTokenStorage();
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: storage,
      );
      client.dio.httpClientAdapter = PublicAuthAdapter();
      final repository = ApiAuthRepository(client, storage);
      expect(await repository.restoreSession(), isNull);
      final response = await client.dio.post<dynamic>(
        '/auth/login',
        data: {'phone': '+77000000004', 'password': 'Test-password-123'},
      );
      expect(response.statusCode, 202);
      client.dio.close();
    },
  );
}
