import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/home/public_directory_screen.dart';

class DirectoryAdapter implements HttpClientAdapter {
  final queries = <String>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    dynamic data;
    if (options.path == '/organization/contacts') {
      data = [
        {
          'id': 'contact',
          'name': 'Отдел кадров',
          'position': 'Специалист',
          'phone': '+77075551234',
          'active': true,
        },
      ];
    } else if (options.path.endsWith('/person')) {
      data = {
        'full_name': 'Айбек Жұмабаев',
        'position': 'Монтажник',
        'city': 'Липецк',
        'rating': '4.9',
        'work_status': 'WORKING',
        'shifts': 5,
        'hours': '42.5',
        'rating_history': [],
        'bonus_history': [],
        'phone': 'PRIVATE-PHONE',
        'salary': 'PRIVATE-SALARY',
        'iban': 'PRIVATE-IBAN',
      };
    } else {
      queries.add('${options.queryParameters['q']}');
      data = {
        'items': [
          {
            'id': 'person',
            'full_name': 'Айбек Жұмабаев',
            'position': 'Монтажник',
            'city': 'Липецк',
            'rating': '4.9',
          },
        ],
        'next_offset': null,
      };
    }
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  Future<ApiClient> mount(
    WidgetTester tester,
    DirectoryAdapter adapter, {
    bool contacts = false,
    bool manage = false,
  }) async {
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          home: PublicDirectoryScreen(contacts: contacts, manage: manage),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return client;
  }

  testWidgets(
    'public profile displays only public details and search reaches API',
    (tester) async {
      final adapter = DirectoryAdapter();
      final client = await mount(tester, adapter);
      await tester.enterText(
        find.byKey(const Key('public_directory_search')),
        'Айбек',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(adapter.queries.last, 'Айбек');
      await tester.tap(find.text('Айбек Жұмабаев'));
      await tester.pumpAndSettle();
      expect(find.text('5 / 42.5'), findsOneWidget);
      expect(find.textContaining('PRIVATE-'), findsNothing);
      expect(find.text('История рейтинга'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    },
  );
  testWidgets(
    'organization contacts read-only mode has no create or edit actions',
    (tester) async {
      final client = await mount(tester, DirectoryAdapter(), contacts: true);
      expect(find.text('Отдел кадров'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      await tester.tap(find.text('Отдел кадров'));
      await tester.pumpAndSettle();
      expect(find.text('+77075551234'), findsOneWidget);
      expect(find.byIcon(LucideIcons.pencil), findsNothing);
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    },
  );
  testWidgets('admin contact directory exposes create action', (tester) async {
    final client = await mount(
      tester,
      DirectoryAdapter(),
      contacts: true,
      manage: true,
    );
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(find.text('Добавить контакт'), findsOneWidget);
    expect(find.textContaining('Должность'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
}
