import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:m1917/features/home/object_details_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/home/admin_resource_screen.dart';
import 'package:m1917/features/home/admin_resources.dart';
import 'package:m1917/features/home/boss_resources.dart';

import 'admin_panel_test.dart' show PanelAdapter, mount;

class _TrackingAdapter extends PanelAdapter {
  final reads = <String>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) {
    reads.add(options.uri.path);
    return super.fetch(options, stream, cancel);
  }
}

void main() {
  testWidgets('admin list opens page without finance or mutation actions', (
    tester,
  ) async {
    final adapter = _TrackingAdapter();
    await mount(
      tester,
      adapter,
      AdminResourceScreen(resource: adminResources['/admin/objects']!),
    );
    await tester.tap(find.text('Объект №1'));
    await tester.pumpAndSettle();
    expect(find.byType(ObjectDetailsScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byKey(const Key('object_detail_edit')), findsNothing);
    expect(find.text('Расходы'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('object_detail_tab_2')));
    await tester.pumpAndSettle();
    expect(adapter.reads.any((path) => path.startsWith('/boss/')), isFalse);
    expect(tester.takeException(), isNull);
  });
  testWidgets('admin object catalogue is read only', (tester) async {
    final resource = adminResources['/admin/objects']!;
    expect(resource.canCreate, isFalse);
    expect(resource.canDelete, isFalse);
    expect(resource.editFields, isNull);
    await mount(
      tester,
      PanelAdapter(),
      AdminResourceScreen(resource: resource),
    );
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('boss can open object creation', (tester) async {
    final resource = bossResources['/boss/objects']!;
    final adapter = PanelAdapter();
    await mount(tester, adapter, AdminResourceScreen(resource: resource));
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Название *'), findsWidgets);
    expect(find.text('Адрес *'), findsWidgets);
    expect(resource.editFields, isNotNull);
    expect(resource.canDelete, isTrue);
    expect(tester.takeException(), isNull);
  });
}
