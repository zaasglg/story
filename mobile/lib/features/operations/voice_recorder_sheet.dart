import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../auth/data/auth_repository.dart';
import 'voice_capture.dart';
import 'voice_player.dart';

class VoiceRecordButton extends ConsumerStatefulWidget {
  const VoiceRecordButton({
    required this.threadId,
    required this.onSent,
    super.key,
  });
  final String threadId;
  final VoidCallback onSent;
  @override
  ConsumerState<VoiceRecordButton> createState() => _VoiceRecordButtonState();
}

class _VoiceRecordButtonState extends ConsumerState<VoiceRecordButton>
    with WidgetsBindingObserver {
  VoiceCapture? _capture;
  Future<bool>? _starting;
  bool _holding = false;
  bool _finishing = false;
  bool _open = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _record({VoiceClip? clip}) async {
    if (_open || !mounted) return;
    _open = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (_) => VoiceRecorderSheet(
          threadId: widget.threadId,
          onSent: widget.onSent,
          initialClip: clip,
        ),
      );
    } finally {
      _open = false;
    }
  }

  void _begin() {
    if (_holding || _finishing || _open) return;
    final capture = ref.read(voiceCaptureProvider)();
    _capture = capture;
    setState(() => _holding = true);
    _starting = capture.start();
  }

  Future<void> _finish({bool cancel = false}) async {
    final capture = _capture;
    if (capture == null || _finishing) return;
    _finishing = true;
    VoiceClip? clip;
    try {
      final allowed = await _starting!;
      if (cancel || !mounted) {
        await capture.cancel();
      } else if (allowed) {
        clip = await capture.stop();
      } else {
        throw StateError('microphone_denied');
      }
    } catch (_) {
      if (mounted && !cancel) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Не удалось записать сообщение. Проверьте доступ к микрофону.',
            ),
          ),
        );
      }
    } finally {
      await capture.dispose().catchError((Object _) {});
      _capture = null;
      _starting = null;
      _finishing = false;
      if (mounted) setState(() => _holding = false);
    }
    if (mounted && clip != null) await _record(clip: clip);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_finish(cancel: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(
      _capture?.dispose().catchError((Object _) {}) ?? Future<void>.value(),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Удерживайте для записи. Сдвиньте влево для отмены.',
    button: true,
    child: GestureDetector(
      onLongPressStart: (_) => _begin(),
      onLongPressEnd: (_) => unawaited(_finish()),
      onLongPressMoveUpdate: (details) {
        if (details.localOffsetFromOrigin.dx < -80) {
          unawaited(_finish(cancel: true));
        }
      },
      onLongPressCancel: () => unawaited(_finish(cancel: true)),
      child: IconButton(
        icon: Icon(_holding ? LucideIcons.square : LucideIcons.mic),
        onPressed: () => _record(),
      ),
    ),
  );
}

class VoiceRecorderSheet extends ConsumerStatefulWidget {
  const VoiceRecorderSheet({
    required this.threadId,
    required this.onSent,
    this.command,
    this.initialClip,
    super.key,
  });
  final String threadId;
  final VoidCallback onSent;
  final ValueNotifier<String?>? command;
  final VoiceClip? initialClip;
  @override
  ConsumerState<VoiceRecorderSheet> createState() => _VoiceRecorderSheetState();
}

class _VoiceRecorderSheetState extends ConsumerState<VoiceRecorderSheet>
    with WidgetsBindingObserver {
  late final VoiceCapture _capture;
  Timer? _timer;
  final _clock = Stopwatch();
  VoiceClip? _clip;
  bool _recording = false;
  bool _foreground = true;
  bool _busy = true;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capture = ref.read(voiceCaptureProvider)();
    widget.command?.addListener(_gestureCommand);
    if (widget.initialClip != null) {
      _clip = widget.initialClip;
      _busy = false;
    } else {
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    try {
      if (!await _capture.start()) {
        if (mounted) {
          setState(() => _error = 'Разрешите доступ к микрофону в настройках');
        }
        return;
      }
      if (!mounted || !_foreground) {
        await _capture.cancel();
        return;
      }
      _clock.start();
      setState(() => _recording = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_clock.elapsed.inSeconds >= 300) {
          unawaited(_stop());
        } else if (mounted) {
          setState(() {});
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось начать запись');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _gestureCommand();
      }
    }
  }

  void _gestureCommand() {
    if (!mounted || _busy || _uploading) return;
    if (widget.command?.value == 'cancel') {
      unawaited(_capture.cancel().catchError((Object _) {}));
      Navigator.of(context).pop();
    } else if (widget.command?.value == 'stop' && _recording) {
      unawaited(_stop());
    }
  }

  Future<void> _stop() async {
    if (!_recording || _busy) return;
    _timer?.cancel();
    _clock.stop();
    setState(() {
      _recording = false;
      _busy = true;
    });
    try {
      final clip = await _capture.stop();
      if (mounted) {
        setState(() {
          _clip = clip;
          if (clip == null) _error = 'Запись слишком короткая';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось сохранить запись');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final clip = _clip;
    if (clip == null || _uploading) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post<dynamic>(
            '/chats/${widget.threadId}/voice',
            options: Options(sendTimeout: const Duration(seconds: 90)),
            data: FormData.fromMap({
              'client_message_id': clip.id,
              'duration_ms': clip.durationMs,
              'file': MultipartFile.fromBytes(
                clip.bytes,
                filename: clip.mime == 'audio/mp4' ? 'voice.m4a' : 'voice.webm',
                contentType: DioMediaType.parse(clip.mime),
              ),
            }),
          );
      if (!mounted) return;
      // Allow the route to pop after the upload has finished.
      setState(() => _uploading = false);
      widget.onSent();
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _uploading = false;
          _error = 'Не удалось отправить запись. Повторите отправку.';
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (state != AppLifecycleState.resumed && _recording) unawaited(_stop());
  }

  @override
  void dispose() {
    widget.command?.removeListener(_gestureCommand);
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_capture.dispose().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_uploading,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: AppText(
                    'Голосовое сообщение',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: _uploading
                      ? null
                      : () => Navigator.of(context).pop(),
                  tooltip: tr(context, 'Отменить запись'),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_error != null)
              AppText(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_busy) const Center(child: CircularProgressIndicator()),
            if (_recording) ...[
              Text(
                voiceTime(_clock.elapsedMilliseconds),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 12),
              const AppText(
                'Идёт запись · до 5 минут',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _busy ? null : _stop,
                icon: const Icon(LucideIcons.square),
                label: const AppText('Остановить запись'),
              ),
            ],
            if (_clip case final clip?) ...[
              Center(
                child: VoicePlayer(
                  bytes: clip.bytes,
                  durationMs: clip.durationMs,
                  mime: clip.mime,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _uploading ? null : _send,
                icon: _uploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.send),
                label: AppText(_uploading ? 'Отправка…' : 'Отправить запись'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
