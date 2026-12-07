import 'dart:math';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import 'voice_file_web.dart' if (dart.library.io) 'voice_file_native.dart';

class VoiceClip {
  const VoiceClip(this.bytes, this.durationMs, this.id, this.mime);
  final Uint8List bytes;
  final int durationMs;
  final String id;
  final String mime;
}

abstract interface class VoiceCapture {
  Future<bool> start();
  Future<VoiceClip?> stop();
  Future<void> cancel();
  Future<void> dispose();
}

final voiceCaptureProvider = Provider<VoiceCapture Function()>(
  (ref) => DeviceVoiceCapture.new,
);

class DeviceVoiceCapture implements VoiceCapture {
  final _recorder = AudioRecorder();
  final _clock = Stopwatch();
  final _id = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  String? _path;

  @override
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    _path = await voiceRecordingPath(_id);
    final encoder =
        kIsWeb && !await _recorder.isEncoderSupported(AudioEncoder.aacLc)
        ? AudioEncoder.opus
        : AudioEncoder.aacLc;
    await _recorder.start(
      RecordConfig(
        encoder: encoder,
        bitRate: 96000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: _path!,
    );
    _clock.start();
    return true;
  }

  @override
  Future<VoiceClip?> stop() async {
    _clock.stop();
    final path = await _recorder.stop();
    if (path == null) return null;
    try {
      final bytes = await XFile(path).readAsBytes();
      if (_clock.elapsedMilliseconds < 500) return null;
      return VoiceClip(
        bytes,
        _clock.elapsedMilliseconds.clamp(500, 300000),
        _id,
        bytes.length > 8 && String.fromCharCodes(bytes.sublist(4, 8)) == 'ftyp'
            ? 'audio/mp4'
            : (bytes.length > 4 &&
                      String.fromCharCodes(bytes.sublist(0, 4)) == 'OggS'
                  ? 'audio/ogg'
                  : 'audio/webm'),
      );
    } finally {
      await removeVoiceRecording(path);
    }
  }

  @override
  Future<void> cancel() async {
    _clock.stop();
    await _recorder.cancel();
  }

  @override
  Future<void> dispose() async {
    try {
      await cancel();
    } finally {
      await _recorder.dispose();
      if (_path != null) await removeVoiceRecording(_path!);
    }
  }
}
