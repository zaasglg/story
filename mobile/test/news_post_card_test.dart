import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/news/domain/news_post.dart';
import 'package:m1917/features/news/presentation/news_feed_screen.dart';

void main() {
  final post = NewsPost(
    id: 'post-1',
    title: 'План работ',
    body: 'Смена начинается в 08:00.',
    authorName: 'Администратор',
    authorRole: 'ADMIN',
    createdAt: DateTime.utc(2026, 11, 6, 8),
  );

  Widget card({VoidCallback? onDelete}) => MaterialApp(
    home: Scaffold(
      body: NewsPostCard(
        post: post,
        loadImage: (_) async => Uint8List(0),
        onDelete: onDelete,
      ),
    ),
  );

  testWidgets('read-only post has no delete menu', (tester) async {
    await tester.pumpWidget(card());

    expect(find.byKey(const ValueKey('news_post_menu_post-1')), findsNothing);
    expect(find.text('План работ'), findsOneWidget);
  });

  testWidgets('manager can choose delete from post menu', (tester) async {
    var deleted = false;
    await tester.pumpWidget(card(onDelete: () => deleted = true));

    await tester.tap(find.byKey(const ValueKey('news_post_menu_post-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();

    expect(deleted, isTrue);
  });
}
