import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/administrators_screen.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount, save;

class AdministratorsAdapter extends PanelAdapter {
  final requests = <RequestOptions>[];
  String status = 'ACTIVE';
  bool created = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.uri.path.startsWith('/boss/administrators')) {
      requests.add(options);
      Object data = {};
      var code = 200;
      if (options.method == 'GET') {
        data = [
          {
            'id': 'admin',
            'full_name': 'Руслан Ахметов',
            'phone': '+77075550222',
            'status': status,
          },
          if (created)
            {
              'id': 'new',
              'full_name': 'Новый администратор',
              'phone': '+77075550223',
              'status': 'ACTIVE',
            },
        ];
      } else if (options.uri.path.endsWith('/status')) {
        status = (options.data as Map)['status'] as String;
      } else if (options.uri.path.endsWith('/password')) {
        code = 204;
      } else {
        created = true;
        code = 201;
      }
      return ResponseBody.fromString(
        code == 204 ? '' : jsonEncode(data),
        code,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return super.fetch(options, stream, cancel);
  }
}

Finder field(String label) => find.widgetWithText(TextFormField, '$label *');

void main() {
  testWidgets('boss creates an administrator using a masked password field', (
    tester,
  ) async {
    final adapter = AdministratorsAdapter();
    await mount(tester, adapter, const AdministratorsScreen());
    await tester.tap(find.text('Добавить администратора'));
    await tester.pumpAndSettle();
    await tester.enterText(field('ФИО'), 'Новый администратор');
    await tester.enterText(field('Телефон'), '+77075550223');
    await tester.enterText(field('Пароль'), 'Secret-pass-123');
    final password = tester.widget<TextField>(
      find.descendant(of: field('Пароль'), matching: find.byType(TextField)),
    );
    expect(password.obscureText, isTrue);
    await save(tester);
    final write = adapter.requests.firstWhere((r) => r.method == 'POST');
    expect((write.data as Map)['phone'], '+77075550223');
    expect((write.data as Map).containsKey('role'), isFalse);
    expect(find.text('Новый администратор'), findsOneWidget);
  });

  testWidgets('blocking requires confirmation and reset uses a separate form', (
    tester,
  ) async {
    final adapter = AdministratorsAdapter();
    await mount(tester, adapter, const AdministratorsScreen());
    await tester.tap(find.text('Руслан Ахметов'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Заблокировать'));
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.method == 'PUT'), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Заблокировать'));
    await tester.pumpAndSettle();
    expect(adapter.status, 'BLOCKED');
    expect(find.text('Заблокирован'), findsOneWidget);
    await tester.tap(find.text('Руслан Ахметов'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить пароль'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Новый пароль'), 'Changed-pass-456');
    await save(tester);
    expect(
      adapter.requests
          .where((r) => r.uri.path.endsWith('/password'))
          .single
          .data,
      {'password': 'Changed-pass-456'},
    );
  });

  testWidgets('administrator list fits narrow phone and searches through API', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = AdministratorsAdapter();
    await mount(
      tester,
      adapter,
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 900),
          textScaler: TextScaler.linear(1.6),
        ),
        child: const AdministratorsScreen(),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Руслан');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.uri.queryParameters['q'], 'Руслан');
    await tester.tap(find.text('Руслан Ахметов'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
