import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/config/app_config.dart';
import 'package:m1917/features/operations/chat_live_connection.dart';

void main() {
  test('default API uses the production backend', () {
    expect(AppConfig.apiBaseUrl, 'https://api.m1917.kz/api/v1');
    expect(
      chatSocketUri(AppConfig.apiBaseUrl, 'thread').toString(),
      'wss://api.m1917.kz/api/v1/chats/thread/events',
    );
  });
}
