import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/operations/communications_screen.dart';
import 'package:m1917/features/operations/work_screen.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';

class HistoryAdapter implements HttpClientAdapter {
  RequestOptions? request;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode([
        {
          'id': 'old',
          'body': 'Older message',
          'created_at': '2026-10-01T00:00:00Z',
        },
      ]),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('read-only chat shows messages without composer controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          workDaysProvider('/chats/thread/messages').overrideWith(
            (ref) async => [
              {
                'id': 'message',
                'body': 'Объявление для работников',
                'created_at': '2026-11-06T10:00:00Z',
              },
            ],
          ),
        ],
        child: const MaterialApp(
          locale: Locale('ru'),
          supportedLocales: [Locale('ru'), Locale('kk')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: ChatMessagesScreen(threadId: 'thread', readOnly: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Объявление для работников'), findsOneWidget);
    expect(find.text('Только для чтения'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(LucideIcons.send), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final title in ['Общий чат', 'Асан Оразғали']) {
    testWidgets('$title shows authors, bubble direction and readable dates', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
            workDaysProvider('/chats/thread/messages').overrideWith(
              (ref) async => [
                {
                  'id': 'own',
                  'body': 'Моё сообщение',
                  'sender_name': 'Worker User',
                  'is_own': true,
                  'created_at': '2026-10-29T10:45:00Z',
                },
                {
                  'id': 'other',
                  'body': 'Всем привет',
                  'sender_name': 'Асан Оразғали',
                  'is_own': false,
                  'created_at': '2026-10-28T10:45:00Z',
                },
              ],
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('kk')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: ChatMessagesScreen(threadId: 'thread', title: title),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Вы'), findsOneWidget);
      expect(
        find.text('Асан Оразғали'),
        title == 'Общий чат' ? findsOneWidget : findsNWidgets(2),
      );
      final own = tester.getRect(find.byKey(const ValueKey('outgoing-bubble')));
      final other = tester.getRect(
        find.byKey(const ValueKey('incoming-bubble')),
      );
      expect(own.right, greaterThan(other.right));
      expect(own.left, greaterThan(other.left));
      expect(find.textContaining('2026-10-29T'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('message bodies are never translated with interface language', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          workDaysProvider('/chats/thread/messages').overrideWith(
            (ref) async => [
              {
                'id': 'one',
                'body': 'Готово',
                'created_at': '2026-10-29T00:00:00Z',
              },
              {
                'id': 'two',
                'body': 'Сохранить',
                'created_at': '2026-10-29T00:00:01Z',
              },
            ],
          ),
        ],
        child: const MaterialApp(
          locale: Locale('kk'),
          supportedLocales: [Locale('kk'), Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: ChatMessagesScreen(threadId: 'thread'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Готово'), findsOneWidget);
    expect(find.text('Сохранить'), findsOneWidget);
    expect(find.text('Дайын'), findsNothing);
    expect(find.text('Сақтау'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('notification titles and bodies remain original text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDaysProvider('/me/notifications').overrideWith(
            (ref) async => [
              {'id': 'one', 'title': 'Сохранить', 'body': 'Готово'},
            ],
          ),
        ],
        child: const MaterialApp(
          locale: Locale('kk'),
          supportedLocales: [Locale('kk'), Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: CommunicationsScreen(notifications: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Сохранить'), findsOneWidget);
    expect(find.text('Готово'), findsOneWidget);
    expect(find.text('Дайын'), findsNothing);
  });
  testWidgets('chat loads older messages using its own oldest cursor', (
    tester,
  ) async {
    final adapter = HistoryAdapter();
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          apiClientProvider.overrideWithValue(client),
          workDaysProvider('/chats/thread/messages').overrideWith(
            (ref) async => List.generate(
              50,
              (i) => {
                'id': i.toString().padLeft(2, '0'),
                'body': 'Message $i',
                'created_at': '2026-10-06T00:00:00Z',
              },
            ),
          ),
        ],
        child: const MaterialApp(home: ChatMessagesScreen(threadId: 'thread')),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    for (var i = 0; i < 3; i++) {
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(adapter.request!.path, '/chats/thread/messages');
    expect(adapter.request!.queryParameters['before_id'], '49');
    expect(find.text('Ескі хабарламаларды жүктеу'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    client.dio.close();
  });
  testWidgets('chat polling pauses in background and stops after disposal', (
    tester,
  ) async {
    var reads = 0;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          workDaysProvider('/chats/thread/messages').overrideWith((ref) async {
            reads++;
            return [
              {
                'id': 'message',
                'body': 'Hello',
                'created_at': '2026-10-06T00:00:00Z',
              },
            ];
          }),
        ],
        child: const MaterialApp(home: ChatMessagesScreen(threadId: 'thread')),
      ),
    );
    await tester.pumpAndSettle();
    expect(reads, 1);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text('Hello'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 20));
    expect(reads, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(
      reads,
      3,
    ); // Resume immediately catches up, without waiting ten seconds.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(reads, 4);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
    expect(reads, 4);
  });
}
