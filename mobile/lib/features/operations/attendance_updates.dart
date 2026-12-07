import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/account_scope.dart';
import '../auth/data/auth_repository.dart';
import '../home/management_repository.dart';
import 'attendance_screen.dart';
import 'chat_live_connection.dart';

final attendanceSocketFactoryProvider = Provider<ChatSocketFactory?>(
  (ref) => null,
);

/// WebSocket hints plus durable HTTP replay. Cursor advances only after applying
/// invalidations; reconnects and lost hints never discard committed QR events.
final attendanceUpdatesProvider = Provider.autoDispose<void>((ref) {
  ref.watch(accountScopeProvider);
  final client = ref.read(apiClientProvider);
  var cursor = 0;
  var busy = false;
  var disposed = false;
  var again = false;
  Future<void> replay() async {
    again = true;
    if (busy || disposed) return;
    busy = true;
    try {
      if (await client.readAccessToken() == null) return;
      while (again && !disposed) {
        again = false;
        final response = await client.dio.get<Map<String, dynamic>>(
          '/admin/attendance-events',
          queryParameters: {'after': cursor, 'limit': 500},
        );
        if (disposed) return;
        final data = response.data!;
        if ((data['events'] as List).isNotEmpty) {
          ref.invalidate(attendancePageProvider);
          ref.invalidate(managementRecordProvider);
          ref.invalidate(managementListProvider);
          ref.invalidate(managementPageProvider);
        }
        cursor = data['cursor'] as int;
        again = data['has_more'] == true || again;
      }
    } catch (_) {
      // Preserve the last applied cursor. The socket and polling both retry.
    } finally {
      busy = false;
    }
  }

  final base = Uri.parse(client.dio.options.baseUrl);
  final connection = ChatLiveConnection(
    uri: base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path:
          '${base.path.replaceAll(RegExp(r'/$'), '')}/admin/attendance-events/live',
      query: null,
    ),
    connect: ref.read(attendanceSocketFactoryProvider),
    accessToken: () async {
      if (await client.readAccessToken() == null) return null;
      await client.dio.get<dynamic>('/me');
      if (disposed) return null;
      return await client.readAccessToken();
    },
    onChanged: () => unawaited(replay()),
  )..start();
  final poll = Timer.periodic(
    const Duration(seconds: 5),
    (_) => unawaited(replay()),
  );
  unawaited(replay());
  ref.onDispose(() {
    disposed = true;
    poll.cancel();
    connection.stop();
  });
});
