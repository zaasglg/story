import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/operations/chat_live_connection.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class FakeSink implements WebSocketSink {
  final sent = <dynamic>[];
  bool closed = false;
  @override
  void add(dynamic data) => sent.add(data);
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    closed = true;
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future<void> addStream(Stream<dynamic> stream) async {
    await for (final value in stream) {
      add(value);
    }
  }

  @override
  Future<void> get done => Future.value();
}

class FakeSocket implements WebSocketChannel {
  final incoming = StreamController<dynamic>.broadcast(sync: true);
  @override
  final FakeSink sink = FakeSink();
  @override
  Stream<dynamic> get stream => incoming.stream;
  @override
  Future<void> get ready => Future.value();
  @override
  String? get protocol => null;
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('websocket URL preserves API path and contains no credentials', () {
    expect(
      chatSocketUri('https://example.org/api/v1/', 'thread').toString(),
      'wss://example.org/api/v1/chats/thread/events',
    );
    expect(
      chatSocketUri('http://localhost:8000/api/v1', 'thread').scheme,
      'ws',
    );
  });

  testWidgets(
    'authenticates in first frame and invalidates on ready and change',
    (tester) async {
      final socket = FakeSocket();
      var changes = 0;
      final live = ChatLiveConnection(
        uri: Uri.parse('wss://example.org/chat'),
        accessToken: () async => 'private-token',
        connect: (_) => socket,
        onChanged: () => changes++,
      );
      live.start();
      await tester.pump();
      expect(jsonDecode(socket.sink.sent.single as String), {
        'token': 'private-token',
      });
      expect(live.connected, false);
      socket.incoming.add('{"type":"ready"}');
      expect(live.connected, true);
      socket.incoming.add('{"type":"changed"}');
      socket.incoming.add('{"type":"heartbeat"}');
      expect(changes, 2);
      live.stop();
      await socket.incoming.close();
    },
  );

  testWidgets('reconnect gets fresh credentials and stop cancels retry', (
    tester,
  ) async {
    final sockets = <FakeSocket>[];
    var tokens = 0;
    final live = ChatLiveConnection(
      uri: Uri.parse('wss://example.org/chat'),
      accessToken: () async => 'token-${++tokens}',
      connect: (_) {
        final socket = FakeSocket();
        sockets.add(socket);
        return socket;
      },
      onChanged: () {},
    );
    live.start();
    await tester.pump();
    sockets.first.incoming.add('{"type":"ready"}');
    await sockets.first.incoming.close();
    expect(live.connected, false);
    await tester.pump(const Duration(seconds: 1));
    expect(sockets.length, 2);
    expect(
      jsonDecode(sockets.last.sink.sent.single as String)['token'],
      'token-2',
    );
    await sockets.last.incoming.close();
    live.stop();
    await tester.pump(const Duration(seconds: 60));
    expect(sockets.length, 2);
  });

  testWidgets(
    'silent connection times out and paused connections stay stopped',
    (tester) async {
      final socket = FakeSocket();
      var opens = 0;
      final live = ChatLiveConnection(
        uri: Uri.parse('wss://example.org/chat'),
        accessToken: () async => 'token',
        connect: (_) {
          opens++;
          return socket;
        },
        onChanged: () {},
      );
      live.start();
      await tester.pump();
      socket.incoming.add('{"type":"ready"}');
      await tester.pump(const Duration(seconds: 40));
      expect(live.connected, false);
      expect(socket.sink.closed, true);
      live.stop();
      await tester.pump(const Duration(seconds: 60));
      expect(opens, 1);
      await socket.incoming.close();
    },
  );
}
