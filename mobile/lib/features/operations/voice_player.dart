import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/storage/account_scope.dart';
import '../auth/data/auth_repository.dart';

String voiceTime(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

final _playbackProvider = Provider<_VoicePlayback>((ref) {
  ref.watch(accountScopeProvider);
  final playback = _VoicePlayback();
  ref.onDispose(() => unawaited(playback.current?.stop()));
  return playback;
});

class _VoicePlayback {
  AudioPlayer? current;
  Future<void> activate(AudioPlayer player) async {
    if (current != player) await current?.stop();
    current = player;
  }
}

class VoicePlayer extends ConsumerStatefulWidget {
  const VoicePlayer({
    required this.durationMs,
    required this.mime,
    this.url,
    this.bytes,
    super.key,
  });
  final int durationMs;
  final String mime;
  final String? url;
  final Uint8List? bytes;

  @override
  ConsumerState<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends ConsumerState<VoicePlayer> {
  AudioPlayer? _player;
  _VoicePlayback? _coordinator;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _playing = false;
  bool _busy = false;
  Duration _position = Duration.zero;
  Uint8List? _bytes;

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_player == null) {
        _player = AudioPlayer();
        _subscriptions.add(
          _player!.onPlayerStateChanged.listen((state) {
            if (mounted) {
              setState(() => _playing = state == PlayerState.playing);
            }
          }),
        );
        _subscriptions.add(
          _player!.onPositionChanged.listen((position) {
            if (mounted) setState(() => _position = position);
          }),
        );
        _subscriptions.add(
          _player!.onPlayerComplete.listen((_) {
            if (mounted) setState(() => _position = Duration.zero);
          }),
        );
      }
      if (_playing) {
        await _player!.pause();
      } else {
        final playback = ref.read(_playbackProvider);
        _coordinator = playback;
        _bytes ??= widget.bytes;
        if (_bytes == null) {
          final result = await ref
              .read(apiClientProvider)
              .dio
              .get<List<int>>(
                widget.url!,
                options: Options(responseType: ResponseType.bytes),
              );
          _bytes = Uint8List.fromList(result.data!);
        }
        if (!mounted) return;
        await playback.activate(_player!);
        if (!mounted) return;
        await _player!.play(
          BytesSource(_bytes!, mimeType: widget.mime),
          position: _position,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Не удалось воспроизвести запись')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    if (_coordinator?.current == _player) _coordinator?.current = null;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_player?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 220,
    child: Row(
      children: [
        IconButton(
          onPressed: _busy ? null : _toggle,
          tooltip: tr(
            context,
            _playing ? 'Пауза' : 'Слушать голосовое сообщение',
          ),
          icon: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_playing ? LucideIcons.pause : LucideIcons.play),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppText('Голосовое сообщение'),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: (_position.inMilliseconds / widget.durationMs).clamp(
                  0,
                  1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${voiceTime(_position.inMilliseconds)} / ${voiceTime(widget.durationMs)}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
