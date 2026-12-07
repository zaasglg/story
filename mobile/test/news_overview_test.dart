import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/news/data/news_repository.dart';
import 'package:m1917/features/news/data/news_service.dart';
import 'package:m1917/features/news/domain/news_post.dart';
import 'package:m1917/features/news/presentation/news_overview.dart';
import 'package:m1917/features/news/presentation/news_feed_screen.dart';

class _Repository extends NewsRepository {
  _Repository(this.posts) : super(NewsService(Dio()));
  final List<NewsPost> posts;
  @override
  Future<List<NewsPost>> fetchPosts() async => posts;
}

NewsPost post(int day) => NewsPost(
  id: '$day',
  title: 'Announcement $day',
  body: 'Full announcement body $day',
  authorName: 'Author',
  authorRole: 'ADMIN',
  createdAt: DateTime.utc(2026, 11, day),
);

void main() {
  for (final role in UserRole.values) {
    testWidgets(
      '${role.name} shows latest two announcements and opens details',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              newsRepositoryProvider.overrideWithValue(
                _Repository([post(1), post(3), post(2)]),
              ),
            ],
            child: MaterialApp(
              home: Scaffold(body: NewsOverview(role: role)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Announcement 1'), findsNothing);
        expect(find.text('Announcement 2'), findsOneWidget);
        expect(find.text('Announcement 3'), findsOneWidget);
        final tiles = tester
            .widgetList<ListTile>(find.byType(ListTile))
            .toList();
        expect((tiles.first.title! as Text).data, 'Announcement 3');
        await tester.tap(find.byKey(const ValueKey('news_overview_3')));
        await tester.pumpAndSettle();
        expect(find.byType(NewsPostCard), findsOneWidget);
        expect(find.text('Full announcement body 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('empty feed shows empty state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [newsRepositoryProvider.overrideWithValue(_Repository([]))],
        child: const MaterialApp(
          home: Scaffold(body: NewsOverview(role: UserRole.worker)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    expect(find.byKey(const Key('news_overview_all')), findsOneWidget);
    expect(find.text('Объявлений пока нет'), findsOneWidget);
  });
}
