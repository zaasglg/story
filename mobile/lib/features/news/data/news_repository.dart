import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../domain/news_post.dart';
import 'news_service.dart';

class NewsRepository {
  const NewsRepository(this._service);

  final NewsService _service;

  Future<List<NewsPost>> fetchPosts() async {
    final rows = await _service.fetchPosts();
    return rows
        .map((row) {
          return NewsPost(
            id: row['id'] as String,
            title: row['title'] as String,
            body: row['body'] as String,
            authorName: row['author_name'] as String,
            authorRole: row['author_role'] as String,
            createdAt: DateTime.parse(row['created_at'] as String),
            imageUrl: row['image_url'] as String?,
          );
        })
        .toList(growable: false);
  }

  Future<void> createPost({
    required String title,
    required String body,
    Uint8List? imageBytes,
    String? imageName,
  }) => _service.createPost(
    title: title,
    body: body,
    imageBytes: imageBytes,
    imageName: imageName,
  );

  Future<Uint8List> fetchImage(String path) => _service.fetchImage(path);

  Future<void> deletePost(String postId) => _service.deletePost(postId);
}

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  return NewsRepository(NewsService(ref.watch(apiClientProvider).dio));
});

final newsOverviewProvider = FutureProvider.autoDispose<List<NewsPost>>((
  ref,
) async {
  final posts = [...await ref.watch(newsRepositoryProvider).fetchPosts()];
  posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return posts.take(2).toList(growable: false);
});
