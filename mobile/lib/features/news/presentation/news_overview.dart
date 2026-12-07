import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_tokens.dart';
import '../../../core/localization/localized_widgets.dart';
import '../../auth/domain/auth_user.dart';
import '../data/news_repository.dart';
import 'news_feed_screen.dart';

class NewsOverview extends ConsumerWidget {
  const NewsOverview({required this.role, super.key});

  final UserRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(newsOverviewProvider);
    return Column(
      key: const Key('news_overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: AppText(
                'Объявления',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              key: const Key('news_overview_all'),
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const AppText('Новости')),
                      body: NewsFeedScreen(role: role),
                    ),
                  ),
                );
                if (context.mounted) ref.invalidate(newsOverviewProvider);
              },
              child: const AppText('Все объявления'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        posts.when(
          data: (items) => items.isEmpty
              ? const AppText('Объявлений пока нет')
              : Column(
                  children: [
                    for (final post in items) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          key: ValueKey('news_overview_${post.id}'),
                          title: Text(
                            post.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            post.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => Scaffold(
                                appBar: AppBar(
                                  title: const AppText('Объявление'),
                                ),
                                body: SingleChildScrollView(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: NewsPostCard(
                                    post: post,
                                    loadImage: ref
                                        .read(newsRepositoryProvider)
                                        .fetchImage,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ],
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppText('Не удалось загрузить объявления'),
              TextButton(
                onPressed: () => ref.invalidate(newsOverviewProvider),
                child: const AppText('Повторить'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
