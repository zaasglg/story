import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/object_files_tab.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

class FilesAdapter extends PanelAdapter {
  final entries = <Map<String, dynamic>>[
    {
      'id': 'folder',
      'parent_id': null,
      'name': 'Договоры',
      'kind': 'folder',
      'size': 0,
    },
    {
      'id': 'file',
      'parent_id': 'folder',
      'name': 'Договор.pdf',
      'kind': 'file',
      'size': 2048,
    },
  ];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.path.contains('/files')) {
      if (options.method == 'POST') {
        writes.add(options);
        final data = Map<String, dynamic>.from(options.data as Map);
        entries.add({...data, 'id': 'new', 'kind': 'folder', 'size': 0});
        return ResponseBody.fromString(
          jsonEncode(entries.last),
          201,
          headers: {
            'content-type': ['application/json'],
          },
        );
      }
      final parent = options.uri.queryParameters['parent_id'];
      return ResponseBody.fromString(
        jsonEncode(entries.where((e) => e['parent_id'] == parent).toList()),
        200,
        headers: {
          'content-type': ['application/json'],
        },
      );
    }
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  testWidgets('folder navigation and creation', (tester) async {
    final adapter = FilesAdapter();
    await mount(tester, adapter, const ObjectFilesTab(objectId: 'object'));
    expect(find.text('Договоры'), findsOneWidget);
    expect(find.text('Договор.pdf'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('object_files_search')),
      'нет такого файла',
    );
    await tester.pumpAndSettle();
    expect(find.text('Договоры'), findsNothing);
    expect(find.text('Файлы не найдены'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('object_files_search')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Договоры'));
    await tester.pumpAndSettle();
    expect(find.text('Договор.pdf'), findsOneWidget);
    expect(find.textContaining('2.0 КБ'), findsOneWidget);
    await tester.tap(find.text('Файлы объекта'));
    await tester.pumpAndSettle();
    expect(find.text('Договор.pdf'), findsNothing);
    await tester.tap(find.byKey(const Key('object_files_new_folder')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('object_file_name')),
      'Чертежи',
    );
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(adapter.writes.single.data, {'name': 'Чертежи', 'parent_id': null});
    expect(find.text('Чертежи'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
