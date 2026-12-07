import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/home/admin_form.dart';
import 'package:m1917/features/home/admin_resources.dart';

import 'session_storage_test.dart' show SessionAdapter, jsonResponse;

final photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScLbtAAAAABJRU5ErkJggg==',
);

class FakePhotoPicker extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile.fromData(photo, name: 'photo.png', mimeType: 'image/png');
}

class PhotoAdapter implements HttpClientAdapter {
  final writes = <RequestOptions>[];
  int saves = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET') return ResponseBody.fromBytes(photo, 200);
    writes.add(options);
    if (options.path == '/admin/worker-photos' ||
        options.path == '/admin/equipment-photos' ||
        options.path.endsWith('/photo')) {
      return jsonResponse({
        'photo_url': options.path.endsWith('/photo')
            ? '/object-photos/stored'
            : options.path.contains('equipment')
            ? '/equipment-photos/stored'
            : '/photos/stored',
      }, 201);
    }
    return jsonResponse({}, ++saves == 1 ? 500 : 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('object edit uploads a real photo to the object endpoint', (
    tester,
  ) async {
    final original = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = FakePhotoPicker();
    addTearDown(() => ImagePickerPlatform.instance = original);
    final adapter = PhotoAdapter();
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: const MaterialApp(
          home: AdminForm(
            title: 'Изменить: Объекты',
            endpoint: '/boss/objects/object-id',
            method: 'PATCH',
            initial: {'name': 'ЖК Северный'},
            fields: [AdminField('photo_url', 'Фото объекта', required: false)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Фото объекта'), findsOneWidget);
    await tester.tap(find.text('Загрузить фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(adapter.writes.map((request) => request.path), [
      '/boss/objects/object-id/photo',
      '/boss/objects/object-id',
    ]);
    expect(adapter.writes.first.data, isA<FormData>());
    expect(adapter.writes.last.data.containsKey('photo_url'), isFalse);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets(
    'equipment photo uses equipment upload and can be removed while editing',
    (tester) async {
      final original = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = FakePhotoPicker();
      addTearDown(() => ImagePickerPlatform.instance = original);
      final adapter = PhotoAdapter();
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: MemoryTokenStorage(),
      );
      client.dio.httpClientAdapter = adapter;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(client)],
          child: MaterialApp(
            home: AdminForm(
              title: 'Изменить оборудование',
              endpoint: '/admin/equipment/item',
              method: 'PATCH',
              initial: const {'name': 'Каска'},
              fields: adminResources['/admin/equipment']!.editFields!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Фото оборудования'), findsOneWidget);
      await tester.tap(find.text('Загрузить фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(adapter.writes.first.path, '/admin/equipment-photos');
      expect(adapter.writes.last.data['photo_url'], '/equipment-photos/stored');
      await tester.tap(find.text('Убрать фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(adapter.writes.last.data['photo_url'], isNull);
      expect(
        adapter.writes.where((r) => r.path == '/admin/equipment-photos'),
        hasLength(1),
      );
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    },
  );

  testWidgets(
    'photo selection is staged, removable, and uploaded only once across save retry',
    (tester) async {
      final original = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = FakePhotoPicker();
      addTearDown(() => ImagePickerPlatform.instance = original);
      final adapter = PhotoAdapter();
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        tokenStorage: MemoryTokenStorage(),
      );
      client.dio.httpClientAdapter = adapter;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(client)],
          child: const MaterialApp(
            home: AdminForm(
              title: 'Добавить сотрудника',
              endpoint: '/admin/workers',
              fields: [
                AdminField('full_name', 'ФИО'),
                AdminField('photo_url', 'Фото', required: false),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ссылка на фото'), findsNothing);
      await tester.enterText(find.byType(TextFormField), 'Асан');
      await tester.tap(find.text('Загрузить фото'));
      await tester.pumpAndSettle();
      expect(find.text('Заменить фото'), findsOneWidget);
      expect(adapter.writes, isEmpty);
      await tester.tap(find.text('Убрать фото'));
      await tester.pumpAndSettle();
      expect(find.text('Загрузить фото'), findsOneWidget);
      await tester.tap(find.text('Загрузить фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(adapter.writes.map((r) => r.path), [
        '/admin/worker-photos',
        '/admin/workers',
      ]);
      expect(adapter.writes.first.data, isA<FormData>());
      expect(adapter.writes.last.data['photo_url'], '/photos/stored');
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(
        adapter.writes.where((r) => r.path == '/admin/worker-photos'),
        hasLength(1),
      );
      expect(adapter.writes.last.data['photo_url'], '/photos/stored');
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    },
  );

  test('multipart upload can be retried after access token refresh', () async {
    final storage = MemoryTokenStorage();
    await storage.write(
      const AuthTokens(accessToken: 'old', refreshToken: 'refresh'),
    );
    final refresh = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
    refresh.httpClientAdapter = SessionAdapter(
      (_) async => jsonResponse({
        'access_token': 'new',
        'refresh_token': 'rotated',
      }, 200),
    );
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      tokenStorage: storage,
      refreshClient: refresh,
    );
    final bodies = <FormData>[];
    client.dio.httpClientAdapter = SessionAdapter((request) async {
      bodies.add(request.data as FormData);
      return jsonResponse({}, bodies.length == 1 ? 401 : 201);
    });
    final response = await client.dio.post(
      '/admin/worker-photos',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(photo, filename: 'photo.png'),
      }),
    );
    expect(response.statusCode, 201);
    expect(bodies, hasLength(2));
    expect(identical(bodies.first, bodies.last), isFalse);
    client.dispose();
  });
}
