import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/app/theme.dart';
import 'package:m1917/core/network/api_client.dart';
import 'package:m1917/core/storage/token_storage.dart';
import 'package:m1917/features/auth/application/auth_controller.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/security/security_screen.dart';

class SecurityAdapter implements HttpClientAdapter {
  final writes = <RequestOptions>[];
  bool fail = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    dynamic result = [];
    if (options.method != 'GET') {
      writes.add(options);
      result = {'status': 'ok'};
    } else if (options.path == '/me/sessions') {
      result = [
        {
          'id': 'current',
          'device_name': 'This phone',
          'current': true,
          'created_at': '2026-10-22T10:00:00Z',
          'last_used_at': '2026-10-22T10:00:00Z',
        },
        {
          'id': 'other',
          'device_name': 'Old phone',
          'current': false,
          'created_at': '2026-10-21T10:00:00Z',
          'last_used_at': '2026-10-21T10:00:00Z',
        },
      ];
    }
    return ResponseBody.fromString(
      jsonEncode(result),
      fail && options.method == 'POST' ? 503 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class SecurityAuth extends AuthController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
    id: 'worker',
    phone: '+77000000004',
    role: UserRole.worker,
    status: 'ACTIVE',
    fullName: 'Асан',
  );
}

Future<void> mount(
  WidgetTester tester,
  SecurityAdapter adapter,
  Widget screen,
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
        authControllerProvider.overrideWith(SecurityAuth.new),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => screen),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'password validates confirmation and retains draft on network failure',
    (tester) async {
      final adapter = SecurityAdapter()..fail = true;
      await mount(tester, adapter, const PasswordScreen());
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Old-password-123');
      await tester.enterText(fields.at(1), 'New-password-456');
      await tester.enterText(fields.at(2), 'wrong');
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Сменить пароль'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Сменить пароль'));
      await tester.pumpAndSettle();
      expect(find.text('Пароли не совпадают'), findsOneWidget);
      expect(adapter.writes, isEmpty);
      await tester.enterText(fields.at(2), 'New-password-456');
      await tester.tap(find.widgetWithText(FilledButton, 'Сменить пароль'));
      await tester.pumpAndSettle();
      expect(adapter.writes.single.data['new_password'], 'New-password-456');
      expect(
        find.text(
          'Не удалось выполнить действие. Проверьте соединение и повторите.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<TextFormField>(fields.at(1)).controller!.text,
        'New-password-456',
      );
      adapter.fail = false;
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Сменить пароль'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Сменить пароль'));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    },
  );

  testWidgets(
    'session revoke requires confirmation and targets selected device',
    (tester) async {
      final adapter = SecurityAdapter();
      await mount(tester, adapter, const SessionsScreen());
      expect(find.text('This phone · Это устройство'), findsOneWidget);
      await tester.tap(find.byTooltip('Завершить сеанс').last);
      await tester.pumpAndSettle();
      expect(adapter.writes, isEmpty);
      await tester.tap(find.text('Подтвердить'));
      await tester.pumpAndSettle();
      expect(adapter.writes.single.path, '/me/sessions/other');
      expect(adapter.writes.single.method, 'DELETE');
    },
  );

  testWidgets('profile request submits only allowed changed data', (
    tester,
  ) async {
    final adapter = SecurityAdapter();
    await mount(tester, adapter, const ProfileRequestScreen());
    await tester.enterText(find.byType(TextFormField).first, 'Асан Новый');
    await tester.ensureVisible(find.text('Отправить заявку'));
    await tester.tap(find.text('Отправить заявку'));
    await tester.pumpAndSettle();
    expect(adapter.writes.single.path, '/workers/me/change-request');
    expect(adapter.writes.single.data, {'full_name': 'Асан Новый'});
    expect(
      find.text('Заявка отправлена администратору. Профиль пока не изменён.'),
      findsOneWidget,
    );
  });

  testWidgets('recovery accurately explains administrator-assisted process', (
    tester,
  ) async {
    await mount(tester, SecurityAdapter(), const RecoveryHelpScreen());
    expect(
      find.textContaining(
        'Автоматическое восстановление по SMS ещё не подключено.',
      ),
      findsOneWidget,
    );
    expect(find.byType(TextFormField), findsNothing);
  });
}
