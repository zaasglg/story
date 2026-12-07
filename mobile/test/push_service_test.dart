import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/push/push_gateway.dart';
import 'package:m1917/features/push/push_service.dart';

class MemoryPreferences implements PushPreferences {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class FakeGateway implements PushGateway {
  @override
  bool available = true;
  bool granted = true;
  int requests = 0;
  int deleted = 0;
  int initialized = 0;
  String currentToken = 'private-test-token';
  final tokens = StreamController<String>.broadcast();
  final messages = StreamController<PushEvent>.broadcast();
  @override
  String get platform => 'android';
  @override
  Stream<String> get tokenChanges => tokens.stream;
  @override
  Stream<PushEvent> get events => messages.stream;
  @override
  Future<void> initialize() async {
    initialized++;
  }

  @override
  Future<bool> permission({bool request = false}) async {
    if (request) requests++;
    return granted;
  }

  @override
  Future<String?> token() async => currentToken;
  @override
  Future<void> autoInit(bool enabled) async {}
  @override
  Future<void> deleteToken() async {
    deleted++;
  }

  @override
  Future<void> dispose() async {
    await tokens.close();
    await messages.close();
  }
}

class PushAdapter implements HttpClientAdapter {
  final calls = <RequestOptions>[];
  bool fail = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    if (fail) return ResponseBody.fromString('{}', 503);
    return ResponseBody.fromString(
      '{"id":"device-id"}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakeGateway gateway;
  late MemoryPreferences preferences;
  late PushAdapter adapter;
  late PushService service;
  setUp(() {
    gateway = FakeGateway();
    preferences = MemoryPreferences();
    adapter = PushAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    service = PushService(gateway: gateway, dio: dio, preferences: preferences);
  });
  tearDown(() => service.dispose());

  test('registration is opt-in and logout revokes device and token', () async {
    await service.bindUser('worker');
    expect(adapter.calls, isEmpty);
    expect(gateway.requests, 0);
    await service.enable();
    expect(service.status, PushStatus.enabled);
    expect(adapter.calls.single.data['token'], gateway.currentToken);
    expect(gateway.requests, 1);
    await service.beforeLogout();
    expect(adapter.calls.last.method, 'DELETE');
    expect(gateway.deleted, 1);
    await service.sync();
    expect(adapter.calls.length, 2);
  });

  test('permission denial never registers a device', () async {
    gateway.granted = false;
    await service.bindUser('worker');
    await service.enable();
    expect(service.status, PushStatus.denied);
    expect(adapter.calls, isEmpty);
  });

  test(
    'registration can recover from network failure without a new installation',
    () async {
      adapter.fail = true;
      await service.bindUser('worker');
      await service.enable();
      expect(service.status, PushStatus.error);
      final installation = adapter.calls.last.data['installation_id'];
      adapter.fail = false;
      await service.sync();
      expect(service.status, PushStatus.enabled);
      expect(adapter.calls.last.data['installation_id'], installation);
    },
  );

  test('installation and consent are isolated between users', () async {
    await service.bindUser('worker');
    await service.enable();
    final installation = adapter.calls.last.data['installation_id'];
    await service.bindUser('boss');
    expect(service.status, PushStatus.ready);
    expect(adapter.calls.length, 1);
    await service.enable();
    expect(gateway.deleted, 1);
    expect(adapter.calls.last.data['installation_id'], isNot(installation));
  });

  test(
    'token rotation keeps installation and events are deduplicated',
    () async {
      await service.bindUser('worker');
      await service.enable();
      final installation = adapter.calls.last.data['installation_id'];
      gateway.currentToken = 'rotated-private-test-token';
      await service.sync();
      expect(adapter.calls.last.data['installation_id'], installation);
      expect(adapter.calls.last.data['token'], gateway.currentToken);
      final received = <PushEvent>[];
      final subscription = service.events.listen(received.add);
      gateway.messages.add(const PushEvent(id: 'notification'));
      gateway.messages.add(const PushEvent(id: 'notification'));
      await Future<void>.delayed(Duration.zero);
      expect(received.length, 1);
      await subscription.cancel();
    },
  );

  test('unconfigured gateway never initializes or contacts API', () async {
    gateway.available = false;
    await service.bindUser('worker');
    await service.enable();
    await service.beforeLogout();
    expect(gateway.initialized, 0);
    expect(adapter.calls, isEmpty);
  });
}
