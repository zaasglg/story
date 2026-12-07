import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/boss_notes_screen.dart';

import 'admin_panel_test.dart' as panel;

void main() {
  testWidgets('new note saves title and body with Done', (tester) async {
    final adapter = panel.PanelAdapter();
    await panel.mount(tester, adapter, const BossNotesScreen());
    await tester.tap(find.byTooltip('Новая заметка'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note_title')), 'План встречи');
    await tester.enterText(
      find.byKey(const Key('note_body')),
      'Обсудить сроки',
    );
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(adapter.writes.single.path, '/boss/notes');
    expect(adapter.writes.single.data['body'], 'Обсудить сроки');
    expect(find.byKey(const Key('note_body')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('return from editor saves changes instead of discarding text', (
    tester,
  ) async {
    final adapter = panel.PanelAdapter();
    await panel.mount(tester, adapter, const BossNotesScreen());
    await tester.tap(find.byTooltip('Новая заметка'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note_body')), 'Важная запись');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(adapter.writes.single.data['body'], 'Важная запись');
    expect(find.byKey(const Key('note_body')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
