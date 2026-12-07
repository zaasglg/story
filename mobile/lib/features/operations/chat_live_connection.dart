import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

typedef ChatSocketFactory = WebSocketChannel Function(Uri uri);

Uri chatSocketUri(String baseUrl, String threadId) {
  final base = Uri.parse(baseUrl);
  return base.replace(
    scheme: base.scheme == 'https' ? 'wss' : 'ws',
    path: '${base.path.replaceAll(RegExp(r'/$'), '')}/chats/$threadId/events',
    query: null,
    fragment: null,
  );
}

/// Reconnectable invalidation stream; no private message data travels here.
class ChatLiveConnection {
  ChatLiveConnection({
    required this.uri,
    required this.accessToken,
    required this.onChanged,
    ChatSocketFactory? connect,
  }) : _connect = connect ?? WebSocketChannel.connect;

  final Uri uri;
  final Future<String?> Function() accessToken;
  final void Function() onChanged;
  final ChatSocketFactory _connect;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  Timer? _watchdog;
  bool _active = false;
  bool connected = false;
  int _generation = 0;
  int _attempt = 0;

  void start() {
    if (_active) return;
    _active = true;
    unawaited(_open(++_generation));
  }

  Future<void> _open(int generation) async {
    try {
      final token = await accessToken().timeout(const Duration(seconds: 10));
      if (!_active || generation != _generation) return;
      if (token == null) throw StateError('no_session');
      final channel = _connect(uri);
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 8));
      if (!_active || generation != _generation) {
        unawaited(channel.sink.close());
        return;
      }
      channel.sink.add(jsonEncode({'token': token}));
      _watchdog = Timer(const Duration(seconds: 40), () => _lost(generation));
      _subscription = channel.stream.listen(
        (dynamic frame) {
          if (!_active || generation != _generation) return;
          try {
            final message = jsonDecode(frame as String) as Map<String, dynamic>;
            final type = message['type'];
            if (!['ready', 'changed', 'heartbeat'].contains(type)) return;
            _watchdog?.cancel();
            _watchdog = Timer(
              const Duration(seconds: 40),
              () => _lost(generation),
            );
            if (type == 'ready') {
              connected = true;
              _attempt = 0;
              onChanged(); // Catch up on anything missed while disconnected.
            } else if (type == 'changed') {
              onChanged();
            }
          } catch (_) {
            _lost(generation);
          }
        },
        onError: (Object _) => _lost(generation),
        onDone: () => _lost(generation),
      );
    } catch (_) {
      _lost(generation);
    }
  }

  void _lost(int generation) {
    if (!_active || generation != _generation) return;
    connected = false;
    final next = ++_generation;
    _watchdog?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_channel?.sink.close());
    _channel = null;
    final seconds = min(30, 1 << min(_attempt++, 5));
    _retry = Timer(Duration(seconds: seconds), () => unawaited(_open(next)));
  }

  void stop() {
    _active = false;
    connected = false;
    ++_generation;
    _retry?.cancel();
    _watchdog?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_channel?.sink.close());
    _channel = null;
  }
}
