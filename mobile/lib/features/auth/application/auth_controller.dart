import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import 'dart:async';

import '../../../core/storage/account_scope.dart';

import '../data/auth_repository.dart';
import '../domain/auth_user.dart';
import '../../push/push_service.dart';

class AuthController extends AsyncNotifier<AuthUser?> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  Future<AuthUser?> build() async {
    final subscription = ref.read(apiClientProvider).sessionExpired.listen((_) {
      if (!ref.mounted || (!state.isLoading && state.value == null)) return;
      ref.read(accountScopeProvider.notifier).reset();
      state = const AsyncData(null);
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    try {
      return await _repository.restoreSession();
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final temporary = switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError => true,
        DioExceptionType.badResponse =>
          status == 408 || status == 429 || (status != null && status >= 500),
        _ => false,
      };
      if (temporary && ref.mounted) {
        final retry = Timer(const Duration(seconds: 5), () {
          if (ref.mounted && state.hasError) ref.invalidateSelf();
        });
        ref.onDispose(retry.cancel);
      }
      rethrow;
    }
  }

  Future<void> login({required String phone, required String password}) async {
    final user = await _repository.login(
      phone: phone,
      password: password,
      deviceName: 'Atlas Holding Mobile',
    );
    ref.read(accountScopeProvider.notifier).reset();
    state = AsyncData(user);
  }

  Future<void> logout() async {
    state = const AsyncLoading();
    try {
      await ref.read(pushServiceProvider).beforeLogout();
      await _repository.logout();
    } finally {
      ref.read(accountScopeProvider.notifier).reset();
      state = const AsyncData(null);
    }
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthUser?>(
  AuthController.new,
  // Retry only temporary transport errors using the controlled delay above.
  retry: (_, _) => null,
);
