import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../auth/data/auth_repository.dart';
import 'push_gateway.dart';

enum PushStatus { unconfigured, ready, enabled, denied, disabled, error }

abstract interface class PushPreferences {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SecurePushPreferences implements PushPreferences {
  final _storage = const FlutterSecureStorage();
  @override
  Future<String?> read(String key) =>
      _storage.read(key: 'm1917_push_$key').timeout(const Duration(seconds: 5));
  @override
  Future<void> write(String key, String value) => _storage
      .write(key: 'm1917_push_$key', value: value)
      .timeout(const Duration(seconds: 5));
}

class PushService {
  PushService({
    required this.gateway,
    required this.dio,
    required this.preferences,
  });
  final PushGateway gateway;
  final Dio dio;
  final PushPreferences preferences;
  final _states = StreamController<PushStatus>.broadcast();
  final _events = StreamController<PushEvent>.broadcast();
  PushStatus status = PushStatus.unconfigured;
  String? _user;
  int _generation = 0;
  bool _initialized = false;
  bool _disposed = false;
  Future<void> _queue = Future.value();
  StreamSubscription<String>? _tokens;
  StreamSubscription<PushEvent>? _messages;
  Timer? _retry;
  final _seen = <String>{};
  Stream<PushStatus> get states => _states.stream;
  Stream<PushEvent> get events => _events.stream;

  void _state(PushStatus value) {
    if (!_disposed) {
      status = value;
      _states.add(value);
    }
  }

  bool _current(String user, int generation) =>
      !_disposed && _user == user && _generation == generation;
  Future<void> _serial(Future<void> Function() action) {
    final result = _queue.then((_) async {
      if (_disposed) return;
      try {
        await action();
      } catch (_) {
        _state(PushStatus.error);
        _scheduleRetry();
      }
    });
    _queue = result;
    return result;
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    // Listen before SDK initialization so a cold-start notification is not lost.
    _messages = gateway.events.listen((event) {
      if (_user == null || _disposed) return;
      final key = '${event.id}:${event.opened}';
      if (!_seen.add(key)) return;
      if (_seen.length > 200) _seen.remove(_seen.first);
      _events.add(event);
    });
    try {
      await gateway.initialize().timeout(const Duration(seconds: 20));
      _tokens = gateway.tokenChanges.listen((_) {
        unawaited(sync());
      });
      _initialized = true;
    } catch (_) {
      await _messages?.cancel();
      _messages = null;
      rethrow;
    }
  }

  Future<void> bindUser(String? user) {
    if (_user == user) return Future.value();
    _user = user;
    final generation = ++_generation;
    _retry?.cancel();
    _seen.clear();
    if (user == null || !gateway.available) {
      _state(PushStatus.unconfigured);
      return Future.value();
    }
    return _serial(() async {
      await _initialize();
      if (_current(user, generation)) await _sync(user, generation);
    });
  }

  Future<void> sync() {
    final user = _user;
    final generation = _generation;
    if (user == null || !gateway.available) return Future.value();
    return _serial(() async {
      await _initialize();
      if (_current(user, generation)) await _sync(user, generation);
    });
  }

  Future<void> _sync(String user, int generation) async {
    if (await preferences.read('opt_$user') != 'true') {
      _state(PushStatus.ready);
      return;
    }
    if (!await gateway.permission()) {
      _state(PushStatus.denied);
      return;
    }
    final owner = await preferences.read('owner');
    if (owner != null && owner != user) await gateway.deleteToken();
    if (!_current(user, generation)) return;
    await preferences.write('owner', user);
    await gateway.autoInit(true);
    final token = await gateway.token().timeout(const Duration(seconds: 15));
    if (!_current(user, generation)) return;
    if (token == null) {
      _state(PushStatus.error);
      _scheduleRetry();
      return;
    }
    var installation = await preferences.read('installation_$user');
    if (installation == null) {
      final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
      bytes[6] = (bytes[6] & 15) | 64;
      bytes[8] = (bytes[8] & 63) | 128;
      final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      installation =
          '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
      await preferences.write('installation_$user', installation);
    }
    if (!_current(user, generation)) return;
    final response = await dio.post<Map<String, dynamic>>(
      '/me/push-devices',
      data: {
        'installation_id': installation,
        'platform': gateway.platform,
        'token': token,
      },
      options: Options(
        sendTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    await preferences.write('device_$user', response.data!['id'] as String);
    if (_current(user, generation)) {
      _retry?.cancel();
      _state(PushStatus.enabled);
    }
  }

  Future<void> enable() {
    final user = _user;
    final generation = _generation;
    if (user == null || !gateway.available) return Future.value();
    return _serial(() async {
      await _initialize();
      if (!_current(user, generation)) return;
      if (!await gateway.permission(request: true)) {
        _state(PushStatus.denied);
        return;
      }
      await preferences.write('opt_$user', 'true');
      if (_current(user, generation)) await _sync(user, generation);
    });
  }

  Future<void> _cleanup(String? user) async {
    _retry?.cancel();
    if (!gateway.available && !_initialized) return;
    if (user != null) {
      final device = await preferences.read('device_$user');
      if (device != null) {
        try {
          await dio.delete<void>(
            '/me/push-devices/$device',
            options: Options(
              receiveTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
            ),
          );
        } catch (_) {
          /* Session revocation also prevents dispatch. */
        }
      }
    }
    if (_initialized) {
      await gateway.autoInit(false);
      await gateway.deleteToken().timeout(const Duration(seconds: 10));
    }
  }

  Future<void> disable() {
    final user = _user;
    return _serial(() async {
      if (user != null) await preferences.write('opt_$user', 'false');
      await _cleanup(user);
      _state(PushStatus.disabled);
    });
  }

  Future<void> beforeLogout() {
    final user = _user;
    _user = null;
    ++_generation;
    _retry?.cancel();
    _seen.clear();
    return _serial(() async {
      await _cleanup(user);
      _state(PushStatus.disabled);
    });
  }

  void _scheduleRetry() {
    if (_disposed || _user == null || !gateway.available) return;
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 30), () {
      unawaited(sync());
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    _retry?.cancel();
    await _tokens?.cancel();
    await _messages?.cancel();
    await gateway.dispose();
    await _states.close();
    await _events.close();
  }
}

final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(
    gateway: FirebasePushGateway(),
    dio: ref.watch(apiClientProvider).dio,
    preferences: SecurePushPreferences(),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
final pushStatusProvider = StreamProvider<PushStatus>((ref) async* {
  final service = ref.watch(pushServiceProvider);
  yield service.status;
  yield* service.states;
});
final pushEventsProvider = StreamProvider<PushEvent>(
  (ref) => ref.watch(pushServiceProvider).events,
);
