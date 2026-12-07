import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> voiceRecordingPath(String id) async =>
    '${(await getTemporaryDirectory()).path}/voice-$id.m4a';
Future<void> removeVoiceRecording(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}
