import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/operations/attendance_updates.dart';

import 'chat_live_connection_test.dart' show FakeSocket;

class AttendanceFeedAdapter implements HttpClientAdapter {
  final cursors = <int>[];
  bool offline = false;
  int latest = 1;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    dynamic data = {};
    var status = 200;
    if (options.uri.path.endsWith('/admin/attendance-events')) {
      final after = options.queryParameters['after'] as int;
      cursors.add(after);
      if (offline) {
        status = 503;
      } else {
        data = {
          'events': after < latest
              ? [
                  {'id': latest, 'type': 'attendance.changed'},
                ]
              : [],
          'cursor': latest,
          'has_more': false,
        };
      }
    }
    return ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets(
    'lost connection preserves replay cursor, reconnect catches up and polling remains active',
    (tester) async {
      final storage = MemoryTokenStorage();
      await storage.write(
        const AuthTokens(
          accessToken: 'synthetic-token',
          refreshToken: 'synthetic-refresh',
        ),
      );
      final client = ApiClient(
        baseUrl: 'https://test.invalid/api/v1',
        tokenStorage: storage,
      );
      final adapter = AttendanceFeedAdapter();
      client.dio.httpClientAdapter = adapter;
      final socket = FakeSocket();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          attendanceSocketFactoryProvider.overrideWithValue((_) => socket),
        ],
      );
      final subscription = container.listen(
        attendanceUpdatesProvider,
        (_, _) {},
      );
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pump();
      expect(adapter.cursors, [0]);
      adapter.offline = true;
      socket.incoming.add('{"type":"changed"}');
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pump();
      expect(adapter.cursors, [0, 1]);
      adapter.offline = false;
      adapter.latest = 2;
      socket.incoming.add('{"type":"ready"}');
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pump();
      expect(adapter.cursors, [0, 1, 1]);
      socket.incoming.add('{"type":"changed"}');
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pump();
      expect(adapter.cursors.last, 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(adapter.cursors.last, 2);
      subscription.close();
      container.dispose();
      await socket.incoming.close();
      client.dispose();
    },
  );
}
