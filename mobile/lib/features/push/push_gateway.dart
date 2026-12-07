import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../core/config/firebase_config.dart';

class PushEvent {
  const PushEvent({required this.id, this.opened = false});
  final String id;
  final bool opened;
}

abstract interface class PushGateway {
  bool get available;
  String get platform;
  Future<void> initialize();
  Future<bool> permission({bool request = false});
  Future<String?> token();
  Future<void> deleteToken();
  Future<void> autoInit(bool enabled);
  Stream<String> get tokenChanges;
  Stream<PushEvent> get events;
  Future<void> dispose();
}

@pragma('vm:entry-point')
Future<void> firebasePushBackground(RemoteMessage message) async {
  // System notification payloads are displayed by the OS. Do not expose private
  // content, call authenticated endpoints, or log tokens in the background isolate.
  await Firebase.initializeApp(options: FirebaseConfig.options);
}

class FirebasePushGateway implements PushGateway {
  FirebaseMessaging? _messaging;
  final _events = StreamController<PushEvent>.broadcast();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  @override
  bool get available => FirebaseConfig.enabled && FirebaseConfig.supported;
  @override
  String get platform => kIsWeb
      ? 'web'
      : defaultTargetPlatform == TargetPlatform.iOS
      ? 'ios'
      : 'android';
  @override
  Stream<PushEvent> get events => _events.stream;
  @override
  Stream<String> get tokenChanges => _messaging!.onTokenRefresh;

  void _event(RemoteMessage message, bool opened) {
    final id = message.data['notification_id'];
    if (id is String && RegExp(r'^[a-fA-F0-9-]{36}$').hasMatch(id)) {
      _events.add(PushEvent(id: id, opened: opened));
    }
  }

  @override
  Future<void> initialize() async {
    if (_messaging != null) return;
    if (kIsWeb &&
        (FirebaseConfig.options == null || FirebaseConfig.vapidKey.isEmpty)) {
      throw StateError('missing_web_push_configuration');
    }
    await Firebase.initializeApp(options: FirebaseConfig.options);
    _messaging = FirebaseMessaging.instance;
    await _messaging!.setAutoInitEnabled(false);
    if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(firebasePushBackground);
    _subscriptions.add(
      FirebaseMessaging.onMessage.listen((m) => _event(m, false)),
    );
    _subscriptions.add(
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _event(m, true)),
    );
    final initial = await _messaging!.getInitialMessage();
    if (initial != null) _event(initial, true);
  }

  @override
  Future<bool> permission({bool request = false}) async {
    final status = request
        ? await _messaging!.requestPermission(
            alert: true,
            badge: true,
            sound: true,
          )
        : await _messaging!.getNotificationSettings();
    return [
      AuthorizationStatus.authorized,
      AuthorizationStatus.provisional,
    ].contains(status.authorizationStatus);
  }

  @override
  Future<String?> token() async {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        await _messaging!.getAPNSToken() == null) {
      return null;
    }
    return _messaging!.getToken(
      vapidKey: kIsWeb ? FirebaseConfig.vapidKey : null,
    );
  }

  @override
  Future<void> autoInit(bool enabled) =>
      _messaging!.setAutoInitEnabled(enabled);
  @override
  Future<void> deleteToken() async {
    if (_messaging != null) await _messaging!.deleteToken();
  }

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _events.close();
  }
}
