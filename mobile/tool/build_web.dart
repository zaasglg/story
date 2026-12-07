import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> arguments) async {
  final configFile = File(
    arguments.isEmpty ? 'config/firebase.json' : arguments.single,
  );
  final config = configFile.existsSync()
      ? jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>
      : <String, dynamic>{};
  final enabled = '${config['PUSH_ENABLED']}' == 'true';
  final webConfig = enabled
      ? {
          'apiKey': config['FIREBASE_API_KEY'],
          'appId': config['FIREBASE_APP_ID'],
          'projectId': config['FIREBASE_PROJECT_ID'],
          'messagingSenderId': config['FIREBASE_MESSAGING_SENDER_ID'],
          'authDomain': config['FIREBASE_AUTH_DOMAIN'],
          'storageBucket': config['FIREBASE_STORAGE_BUCKET'],
        }
      : null;
  if (enabled &&
      [
        'FIREBASE_API_KEY',
        'FIREBASE_APP_ID',
        'FIREBASE_PROJECT_ID',
        'FIREBASE_MESSAGING_SENDER_ID',
        'FIREBASE_WEB_VAPID_KEY',
      ].any(
        (key) => config[key] is! String || (config[key] as String).isEmpty,
      )) {
    stderr.writeln('Firebase web configuration is incomplete.');
    exitCode = 2;
    return;
  }
  await File(
    'web/firebase-config.js',
  ).writeAsString('self.ALASH_FIREBASE_CONFIG = ${jsonEncode(webConfig)};\n');
  final process = await Process.start('flutter', [
    'build',
    'web',
    '--release',
    '--no-web-resources-cdn',
    if (configFile.existsSync()) '--dart-define-from-file=${configFile.path}',
  ], mode: ProcessStartMode.inheritStdio);
  exitCode = await process.exitCode;
}
