import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/operations/chat_message_bubble.dart';
import 'package:m1917/features/operations/voice_capture.dart';
import 'package:m1917/features/operations/voice_player.dart';
import 'package:m1917/features/operations/voice_recorder_sheet.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

class FakeCapture implements VoiceCapture {
  bool allowed = true;
  bool disposed = false;
  bool cancelled = false;
  @override
  Future<bool> start() async => allowed;
  @override
  Future<VoiceClip?> stop() async => VoiceClip(
    Uint8List.fromList(List.filled(64, 1)),
    1200,
    'stable-id',
    'audio/mp4',
  );
  @override
  Future<void> cancel() async {
    cancelled = true;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await cancel();
  }
}

class VoiceAdapter extends PanelAdapter {
  bool failOnce = false;
  final sentIds = <String>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.uri.path.endsWith('/voice')) {
      final data = options.data as FormData;
      sentIds.add(
        data.fields.firstWhere((e) => e.key == 'client_message_id').value,
      );
      final status = failOnce ? 503 : 201;
      failOnce = false;
      return ResponseBody.fromString(
        jsonEncode({}),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  holdVoiceTests();
  Future<void> open(
    WidgetTester tester,
    FakeCapture capture,
    VoiceAdapter adapter,
    VoidCallback onSent,
  ) async {
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          voiceCaptureProvider.overrideWithValue(() => capture),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: VoiceRecordButton(threadId: 'thread', onSent: onSent),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.mic));
    await tester.pumpAndSettle();
  }

  testWidgets('recording can be cancelled without sending audio', (
    tester,
  ) async {
    final capture = FakeCapture();
    final adapter = VoiceAdapter();
    await open(tester, capture, adapter, () {});
    expect(find.byIcon(LucideIcons.square), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(adapter.sentIds, isEmpty);
    expect(capture.disposed, isTrue);
    expect(capture.cancelled, isTrue);
  });

  testWidgets('permission denial never starts or uploads a recording', (
    tester,
  ) async {
    final capture = FakeCapture()..allowed = false;
    final adapter = VoiceAdapter();
    await open(tester, capture, adapter, () {});
    expect(find.byIcon(LucideIcons.square), findsNothing);
    expect(find.byType(VoicePlayer), findsNothing);
    expect(adapter.sentIds, isEmpty);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
  });

  testWidgets('preview retains recording and id after a failed upload', (
    tester,
  ) async {
    final adapter = VoiceAdapter()..failOnce = true;
    var sent = 0;
    await open(tester, FakeCapture(), adapter, () => sent++);
    await tester.tap(find.byIcon(LucideIcons.square));
    await tester.pumpAndSettle();
    expect(find.byType(VoicePlayer), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.send));
    await tester.pumpAndSettle();
    expect(sent, 0);
    expect(find.byType(VoicePlayer), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.send));
    await tester.pumpAndSettle();
    expect(adapter.sentIds, ['stable-id', 'stable-id']);
    expect(sent, 1);
    expect(find.byType(VoiceRecorderSheet), findsNothing);
  });

  testWidgets(
    'voice bubbles show playback controls and duration on narrow phones',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        VoiceAdapter(),
        const ChatMessageBubble(
          message: {
            'body': 'Голосовое сообщение',
            'is_own': false,
            'sender_name': 'Нұрлан Әбілов',
            'voice_url': '/chats/thread/messages/voice/voice',
            'voice_mime': 'audio/mp4',
            'voice_duration_ms': 65000,
            'created_at': '2026-11-01T10:00:00Z',
          },
        ),
      );
      expect(find.byIcon(LucideIcons.play), findsOneWidget);
      expect(find.text('0:00 / 1:05'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

void holdVoiceTests() {
  testWidgets('hold records, release stops for preview without sending', (
    tester,
  ) async {
    final capture = FakeCapture();
    final adapter = VoiceAdapter();
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          voiceCaptureProvider.overrideWithValue(() => capture),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: VoiceRecordButton(threadId: 'thread', onSent: () {}),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(LucideIcons.mic)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.square), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(VoicePlayer), findsOneWidget);
    expect(adapter.sentIds, isEmpty);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(capture.disposed, isTrue);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('sliding left during hold cancels and sends nothing', (
    tester,
  ) async {
    final capture = FakeCapture();
    final adapter = VoiceAdapter();
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          voiceCaptureProvider.overrideWithValue(() => capture),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: VoiceRecordButton(threadId: 'thread', onSent: () {}),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(LucideIcons.mic)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(adapter.sentIds, isEmpty);
    expect(capture.cancelled, isTrue);
    expect(find.byType(VoicePlayer), findsNothing);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
}
