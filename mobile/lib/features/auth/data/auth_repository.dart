import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/storage/account_scope.dart';
import '../domain/auth_user.dart';

abstract interface class AuthRepository {
  Future<AuthUser?> restoreSession();
  Future<AuthUser> login({
    required String phone,
    required String password,
    required String deviceName,
  });
  Future<void> logout();
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._client, this._storage);

  final ApiClient _client;
  final TokenStorage _storage;

  @override
  Future<AuthUser?> restoreSession() async {
    // An unavailable browser store must still allow a fresh sign-in.
    try {
      if (await _storage.read() == null) return null;
    } catch (_) {
      return null;
    }
    try {
      final response = await _client.dio.get<Map<String, dynamic>>('/me');
      return AuthUser.fromJson(response.data!);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        await _storage.clear();
        return null;
      }
      // Connection failures do not revoke a valid session. Allow startup retry.
      rethrow;
    }
  }

  @override
  Future<AuthUser> login({
    required String phone,
    required String password,
    required String deviceName,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'phone': phone, 'password': password, 'device_name': deviceName},
    );
    final data = response.data!;
    await _storage.write(
      AuthTokens(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String,
      ),
    );
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async {
    final tokens = await _storage.read();
    try {
      await _client.dio.post<void>(
        '/auth/logout',
        data: {'refresh_token': tokens?.refreshToken},
      );
    } finally {
      await _storage.clear();
    }
  }
}

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokenStorage: ref.watch(tokenStorageProvider),
    accountScope: () => ref.mounted ? ref.read(accountScopeProvider) : -1,
  );
  ref.onDispose(client.dispose);
  return client;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return ApiAuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  );
});
