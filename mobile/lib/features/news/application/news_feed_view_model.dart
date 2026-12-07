import 'package:flutter/foundation.dart';

import '../data/news_repository.dart';
import '../domain/news_post.dart';

class NewsFeedViewModel extends ChangeNotifier {
  NewsFeedViewModel(this._repository);

  final NewsRepository _repository;
  List<NewsPost> _posts = const [];
  bool _loading = false;
  Object? _error;

  List<NewsPost> get posts => _posts;
  bool get loading => _loading;
  Object? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _posts = await _repository.fetchPosts();
    } catch (error) {
      _error = error;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> publish({
    required String title,
    required String body,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    await _repository.createPost(
      title: title,
      body: body,
      imageBytes: imageBytes,
      imageName: imageName,
    );
    await load();
  }

  Future<Uint8List> image(String path) => _repository.fetchImage(path);

  Future<void> delete(String postId) async {
    await _repository.deletePost(postId);
    _posts = _posts.where((post) => post.id != postId).toList(growable: false);
    notifyListeners();
  }
}
