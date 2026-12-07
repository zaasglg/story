import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class LocaleStorage {
  Future<String?> read([String? userId]);
  Future<void> write(String code, [String? userId]);
}

class DeviceLocaleStorage implements LocaleStorage {
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read([String? userId]) => _storage.read(key: _key(userId));
  @override
  Future<void> write(String code, [String? userId]) =>
      _storage.write(key: _key(userId), value: code);
  String _key(String? userId) =>
      userId == null ? 'alash_language' : 'alash_language_$userId';
}

final localeStorageProvider = Provider<LocaleStorage>(
  (ref) => DeviceLocaleStorage(),
);
final appLocaleProvider = NotifierProvider<AppLocaleController, Locale>(
  AppLocaleController.new,
);

class AppLocaleController extends Notifier<Locale> {
  String? _userId;
  int _revision = 0;
  @override
  Locale build() {
    final storage = ref.read(localeStorageProvider);
    unawaited(_restore(storage, _userId, ++_revision));
    return const Locale('ru');
  }

  Future<void> _restore(
    LocaleStorage storage,
    String? userId,
    int revision,
  ) async {
    try {
      final code = await storage.read(userId);
      if (ref.mounted &&
          revision == _revision &&
          (code == 'ru' || code == 'kk')) {
        state = Locale(code!);
      }
    } catch (_) {
      // Restricted device storage must not prevent signing in.
    }
  }

  Future<void> bindUser(String? userId) async {
    if (userId == _userId) return;
    _userId = userId;
    state = const Locale('ru');
    await _restore(ref.read(localeStorageProvider), userId, ++_revision);
  }

  Future<void> select(String code) async {
    if (code != 'ru' && code != 'kk') return;
    ++_revision;
    state = Locale(code);
    try {
      await ref.read(localeStorageProvider).write(code, _userId);
    } catch (_) {
      // The language still applies to the current session.
    }
  }
}
