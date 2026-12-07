import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/support_queue_screen.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

class SupportAdapter extends PanelAdapter {
  final reads = <RequestOptions>[];
  var resolved = false;
  var failed = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.uri.path.startsWith('/admin/support-tickets')) {
      Object data;
      if (options.method == 'POST') {
        resolved = true;
        data = {};
      } else {
        reads.add(options);
        data = [
          if (options.uri.queryParameters['status'] != 'RESOLVED' || resolved)
            {
              'id': 'ticket',
              'requester_name': 'Нұрлан Әбілов',
              'subject': 'Камера не работает',
              'body':
                  'Мәтін өзгермейді. ${List.filled(20, 'Подробное описание.').join(' ')}',
              'client_request_id': 'private-id-hidden',
              'created_at': '2026-11-01T10:00:00Z',
              'status': resolved ? 'RESOLVED' : 'OPEN',
            },
        ];
      }
      return ResponseBody.fromString(
        jsonEncode(data),
        failed ? 503 : 200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  testWidgets(
    'support hides internal fields, opens full text and resolves ticket',
    (tester) async {
      final adapter = SupportAdapter();
      await mount(tester, adapter, const SupportQueueScreen());
      expect(find.text('Камера не работает'), findsOneWidget);
      expect(find.text('Нұрлан Әбілов'), findsOneWidget);
      expect(find.text('OPEN'), findsNothing);
      expect(find.textContaining('client_request'), findsNothing);
      expect(find.text('private-id-hidden'), findsNothing);
      await tester.tap(find.text('Камера не работает'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsWidgets);
      expect(find.text('Отметить решённым'), findsOneWidget);
      await tester.tap(find.text('Отметить решённым'));
      await tester.pumpAndSettle();
      expect(adapter.resolved, isTrue);
      expect(find.text('Решено'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search and status filters are sent to the server', (
    tester,
  ) async {
    final adapter = SupportAdapter();
    await mount(tester, adapter, const SupportQueueScreen());
    await tester.enterText(find.byType(TextField), 'Камера');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(adapter.reads.last.uri.queryParameters['q'], 'Камера');
    await tester.tap(find.text('Решённые'));
    await tester.pumpAndSettle();
    expect(adapter.reads.last.uri.queryParameters['status'], 'RESOLVED');
    expect(find.text('Обращений не найдено'), findsOneWidget);
  });

  testWidgets('support handles errors and fits narrow screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = SupportAdapter()..failed = true;
    await mount(
      tester,
      adapter,
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 900),
          textScaler: TextScaler.linear(1.6),
        ),
        child: const SupportQueueScreen(),
      ),
    );
    adapter.failed = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Камера не работает'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
