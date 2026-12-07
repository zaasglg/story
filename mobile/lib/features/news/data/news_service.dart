import 'dart:typed_data';

import 'package:dio/dio.dart';

class NewsService {
  const NewsService(this._dio);

  final Dio _dio;

  Future<List<Map<String, dynamic>>> fetchPosts() async {
    final response = await _dio.get<List<dynamic>>('/posts');
    return response.data!.cast<Map<String, dynamic>>();
  }

  Future<void> createPost({
    required String title,
    required String body,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    await _dio.post<void>(
      '/posts',
      data: FormData.fromMap({
        'title': title,
        'body': body,
        if (imageBytes != null)
          'image': MultipartFile.fromBytes(
            imageBytes,
            filename: imageName ?? 'post.jpg',
          ),
      }),
    );
  }

  Future<Uint8List> fetchImage(String path) async {
    final response = await _dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }

  Future<void> deletePost(String postId) => _dio.delete<void>('/posts/$postId');
}
