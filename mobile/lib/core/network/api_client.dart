import 'dart:async';

import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

class ApiClient {
  ApiClient({
    required String baseUrl,
    required this._tokenStorage,
    Dio? refreshClient,
    int Function()? accountScope,
  }) : _accountScope = accountScope ?? (() => 0),
       dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: const Duration(seconds: 10),
           sendTimeout: const Duration(seconds: 10),
           receiveTimeout: const Duration(seconds: 15),
         ),
       ) {
    _refreshClient = refreshClient ?? Dio(dio.options.copyWith());
    dio.interceptors.add(
      InterceptorsWrapper(onRequest: _onRequest, onError: _onError),
    );
  }

  Future<String?> readAccessToken() async =>
      (await _tokenStorage.read())?.accessToken;

  final Dio dio;
  final TokenStorage _tokenStorage;
  final int Function() _accountScope;
  late final Dio _refreshClient;
  Future<bool>? _refreshing;
  final _sessionExpired = StreamController<void>.broadcast(sync: true);
  Stream<void> get sessionExpired => _sessionExpired.stream;

  void dispose() {
    dio.close(force: true);
    _refreshClient.close(force: true);
    unawaited(_sessionExpired.close());
  }

  bool _isPublicAuthPath(String path) {
    return const {'/auth/login', '/auth/refresh'}.contains(path);
  }

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      if (!_isPublicAuthPath(options.path)) {
        final scope = options.extra.putIfAbsent(
          '_alashAccountScope',
          _accountScope,
        );
        final tokens = await _tokenStorage.read();
        if (scope != _accountScope()) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              message: 'Account changed before request could be sent',
            ),
          );
          return;
        }
        if (tokens != null) {
          options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
        }
      }
      handler.next(options);
    } catch (_) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          message: 'Unable to read session storage',
        ),
      );
    }
  }

  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    if (!_isPublicAuthPath(request.path) &&
        request.extra['_alashAccountScope'] != _accountScope()) {
      handler.next(error);
      return;
    }
    final canRefresh =
        error.response?.statusCode == 401 &&
        request.extra['retried'] != true &&
        !_isPublicAuthPath(request.path);
    if (!canRefresh) {
      if (error.response?.statusCode == 401 &&
          request.extra['retried'] == true &&
          !_isPublicAuthPath(request.path)) {
        final current = await _tokenStorage.read();
        if (current != null &&
            request.headers['Authorization'] ==
                'Bearer ${current.accessToken}') {
          await _tokenStorage.clear();
          _sessionExpired.add(null);
        }
      }
      handler.next(error);
      return;
    }
    try {
      if (!await _refreshOnce()) {
        handler.next(error);
        return;
      }
      final tokens = await _tokenStorage.read();
      if (tokens == null) {
        handler.next(error);
        return;
      }
      request.extra['retried'] = true;
      request.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      if (request.data is FormData) {
        request.data = (request.data as FormData).clone();
      }
      handler.resolve(await dio.fetch<dynamic>(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    } catch (cause, stackTrace) {
      handler.reject(
        DioException(
          requestOptions: request,
          error: cause,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  Future<bool> _refreshOnce() {
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _refresh() async {
    final scope = _accountScope();
    final tokens = await _tokenStorage.read();
    if (scope != _accountScope()) return false;
    if (tokens == null) {
      _sessionExpired.add(null);
      return false;
    }
    try {
      final response = await _refreshClient.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': tokens.refreshToken},
      );
      final data = response.data!;
      final current = await _tokenStorage.read();
      if (scope != _accountScope() ||
          current?.refreshToken != tokens.refreshToken) {
        return false;
      }
      await _tokenStorage.write(
        AuthTokens(
          accessToken: data['access_token'] as String,
          refreshToken: data['refresh_token'] as String,
        ),
      );
      return true;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        final current = await _tokenStorage.read();
        if (scope != _accountScope() ||
            current?.refreshToken != tokens.refreshToken) {
          return false;
        }
        await _tokenStorage.clear();
        _sessionExpired.add(null);
        return false;
      }
      rethrow;
    }
  }
}
