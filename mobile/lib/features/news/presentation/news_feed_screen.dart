import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/design_tokens.dart';
import '../../../app/theme.dart';
import '../../../core/localization/date_time_format.dart';
import '../../../core/localization/localized_widgets.dart';
import '../../auth/domain/auth_user.dart';
import '../application/news_feed_view_model.dart';
import '../data/news_repository.dart';
import '../domain/news_post.dart';

class NewsFeedScreen extends ConsumerStatefulWidget {
  const NewsFeedScreen({required this.role, super.key});

  final UserRole role;

  @override
  ConsumerState<NewsFeedScreen> createState() => _NewsFeedScreenState();
}

class _NewsFeedScreenState extends ConsumerState<NewsFeedScreen> {
  late final NewsFeedViewModel viewModel;

  bool get canPublish =>
      widget.role == UserRole.admin || widget.role == UserRole.boss;

  @override
  void initState() {
    super.initState();
    viewModel = NewsFeedViewModel(ref.read(newsRepositoryProvider));
    viewModel.load();
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  Future<void> openComposer() async {
    final published = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewsComposerScreen(viewModel: viewModel),
      ),
    );
    if (published == true && mounted) {
      ref.invalidate(newsOverviewProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Публикация добавлена в ленту')),
      );
    }
  }

  Future<void> confirmDelete(NewsPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Удалить публикацию?'),
        content: AppText(
          '«${post.title}» исчезнет из ленты у всех сотрудников.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            key: const Key('news_confirm_delete'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await viewModel.delete(post.id);
      ref.invalidate(newsOverviewProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: AppText('Публикация удалена')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Не удалось удалить публикацию')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      floatingActionButton: canPublish
          ? FloatingActionButton.extended(
              key: const Key('news_create_post'),
              onPressed: openComposer,
              icon: const Icon(LucideIcons.plus),
              label: const AppText('Создать пост'),
            )
          : null,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            if (viewModel.loading && viewModel.posts.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (viewModel.error != null && viewModel.posts.isEmpty) {
              return _FeedError(onRetry: viewModel.load);
            }
            return RefreshIndicator(
              onRefresh: viewModel.load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    sliver: SliverToBoxAdapter(child: _FeedIntro()),
                  ),
                  if (viewModel.posts.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyFeed(),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        canPublish
                            ? AppSizes.navigationHeight + AppSpacing.xxl
                            : AppSpacing.xl,
                      ),
                      sliver: SliverList.builder(
                        itemCount: viewModel.posts.length,
                        itemBuilder: (context, index) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: NewsPostCard(
                            post: viewModel.posts[index],
                            loadImage: viewModel.image,
                            onDelete: canPublish
                                ? () => confirmDelete(viewModel.posts[index])
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FeedIntro extends StatelessWidget {
  const _FeedIntro();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Новости компании',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Обновления, объявления и важные события Atlas Holding.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class NewsPostCard extends StatelessWidget {
  const NewsPostCard({
    required this.post,
    required this.loadImage,
    this.onDelete,
    super.key,
  });

  final NewsPost post;
  final Future<Uint8List> Function(String path) loadImage;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final imageUrl = post.imageUrl;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentWidth),
        child: Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: CircleAvatar(
                  child: AppText(
                    post.authorName.isEmpty
                        ? 'A'
                        : post.authorName[0].toUpperCase(),
                  ),
                ),
                title: Text(
                  post.authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${_roleLabel(post.authorRole)} • ${formatDateTimeValue(post.createdAt)}',
                ),
                trailing: onDelete == null
                    ? null
                    : PopupMenuButton<String>(
                        key: ValueKey('news_post_menu_${post.id}'),
                        tooltip: 'Действия с публикацией',
                        onSelected: (_) => onDelete!(),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(LucideIcons.trash2),
                                SizedBox(width: AppSpacing.sm),
                                AppText('Удалить'),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              if (imageUrl != null)
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: FutureBuilder<Uint8List>(
                    future: loadImage(imageUrl),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return Image.memory(
                          snapshot.data!,
                          fit: BoxFit.cover,
                          semanticLabel: 'Фото публикации ${post.title}',
                        );
                      }
                      if (snapshot.hasError) {
                        return ColoredBox(
                          color: AppColors.surfaceContainerLow,
                          child: const Center(
                            child: Icon(LucideIcons.imageOff),
                          ),
                        );
                      }
                      return ColoredBox(
                        color: AppColors.surfaceContainerLow,
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      post.body,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NewsComposerScreen extends StatefulWidget {
  const NewsComposerScreen({required this.viewModel, super.key});

  final NewsFeedViewModel viewModel;

  @override
  State<NewsComposerScreen> createState() => _NewsComposerScreenState();
}

class _NewsComposerScreenState extends State<NewsComposerScreen> {
  final titleController = TextEditingController();
  final bodyController = TextEditingController();
  Uint8List? imageBytes;
  String? imageName;
  bool publishing = false;

  @override
  void dispose() {
    titleController.dispose();
    bodyController.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
      maxWidth: 1600,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      imageBytes = bytes;
      imageName = file.name;
    });
  }

  Future<void> publish() async {
    final title = titleController.text.trim();
    final body = bodyController.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Добавьте заголовок и текст')),
      );
      return;
    }
    setState(() => publishing = true);
    try {
      await widget.viewModel.publish(
        title: title,
        body: body,
        imageBytes: imageBytes,
        imageName: imageName,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => publishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Не удалось опубликовать пост')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Новая публикация')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('news_post_title'),
                    controller: titleController,
                    maxLength: 255,
                    decoration: const InputDecoration(labelText: 'Заголовок'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const Key('news_post_body'),
                    controller: bodyController,
                    minLines: 5,
                    maxLines: 12,
                    maxLength: 5000,
                    decoration: const InputDecoration(
                      labelText: 'Текст публикации',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (imageBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Image.memory(imageBytes!, fit: BoxFit.cover),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: publishing
                          ? null
                          : () => setState(() {
                              imageBytes = null;
                              imageName = null;
                            }),
                      icon: const Icon(LucideIcons.trash2),
                      label: const AppText('Убрать фото'),
                    ),
                  ] else
                    OutlinedButton.icon(
                      key: const Key('news_pick_image'),
                      onPressed: publishing ? null : pickImage,
                      icon: const Icon(LucideIcons.imagePlus),
                      label: const AppText('Добавить фото'),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    key: const Key('news_publish'),
                    onPressed: publishing ? null : publish,
                    icon: publishing
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.send),
                    label: AppText(publishing ? 'Публикация…' : 'Опубликовать'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedError extends StatelessWidget {
  const _FeedError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FilledButton.icon(
        onPressed: onRetry,
        icon: const Icon(LucideIcons.refreshCw),
        label: const AppText('Повторить загрузку'),
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: AppText('Публикаций пока нет', textAlign: TextAlign.center),
      ),
    );
  }
}

String _roleLabel(String role) => switch (role) {
  'BOSS' => 'Руководитель',
  'ADMIN' => 'Администратор',
  'MASTER' => 'Мастер',
  _ => 'Сотрудник',
};
