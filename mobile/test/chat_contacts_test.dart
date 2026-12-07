import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/operations/communications_screen.dart';

class ContactAdapter implements HttpClientAdapter {
  bool paged = false;
  final contactOffsets = <int>[];
  bool created = false;
  bool sent = false;
  final thread = <String, dynamic>{
    'id': 'thread',
    'key': 'direct',
    'peer_name': 'Асан Оразғали',
    'peer_role': 'MASTER',
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    dynamic data;
    if (options.path.startsWith('/chats/contacts')) {
      final offset = int.parse(options.uri.queryParameters['offset'] ?? '0');
      contactOffsets.add(offset);
      data = paged
          ? List.generate(
              55,
              (i) => {
                'id': 'contact-$i',
                'full_name': 'Сотрудник ${i.toString().padLeft(2, '0')}',
                'role': 'WORKER',
              },
            ).skip(offset).take(50).toList()
          : [
              {'id': 'master', 'full_name': 'Асан Оразғали', 'role': 'MASTER'},
            ];
    } else if (options.path == '/chats/direct/master') {
      created = true;
      data = thread;
    } else if (options.path == '/chats') {
      data = created
          ? [
              {...thread, if (sent) 'last_message': 'Привет!'},
            ]
          : [];
    } else if (options.method == 'POST') {
      sent = true;
      data = {};
    } else {
      data = sent
          ? [
              {
                'id': 'msg',
                'body': 'Привет!',
                'created_at': '2026-10-29T10:00:00Z',
              },
            ]
          : [];
    }
    return ResponseBody.fromString(
      jsonEncode(data),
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
  testWidgets('contact picker appends on scroll and stops at last batch', (
    tester,
  ) async {
    final adapter = ContactAdapter()..paged = true;
    final client = ApiClient(
      baseUrl: 'http://localhost',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: const MaterialApp(
          home: Scaffold(body: CommunicationsScreen(notifications: false)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.squarePen));
    await tester.pumpAndSettle();
    expect(adapter.contactOffsets, [0]);
    await tester.drag(find.byType(ListView), const Offset(0, -7000));
    await tester.pumpAndSettle();
    expect(adapter.contactOffsets, [0, 50]);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Сотрудник 54'), findsOneWidget);
    expect(adapter.contactOffsets, [0, 50]);
    await tester.drag(find.byType(ListView), const Offset(0, 9000));
    await tester.pumpAndSettle();
    expect(find.text('Сотрудник 00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('search person, send message, return to named conversation', (
    tester,
  ) async {
    final adapter = ContactAdapter();
    final storage = MemoryTokenStorage();
    final client = ApiClient(
      baseUrl: 'http://localhost',
      tokenStorage: storage,
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CommunicationsScreen(notifications: false)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.squarePen));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Асан');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Асан Оразғали'));
    await tester.pumpAndSettle();
    expect(find.text('Асан Оразғали'), findsOneWidget);
    expect(find.text('Мастер'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Привет!');
    await tester.tap(find.byIcon(LucideIcons.send));
    await tester.pumpAndSettle();
    expect(adapter.sent, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Асан Оразғали'), findsOneWidget);
    expect(find.text('Привет!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
}
