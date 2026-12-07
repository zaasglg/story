import 'package:web/web.dart' as web;

Future<String> voiceRecordingPath(String id) async => 'voice-$id.webm';
Future<void> removeVoiceRecording(String path) async {
  if (path.startsWith('blob:')) web.URL.revokeObjectURL(path);
}
