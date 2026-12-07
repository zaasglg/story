class NewsPost {
  const NewsPost({
    required this.id,
    required this.title,
    required this.body,
    required this.authorName,
    required this.authorRole,
    required this.createdAt,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String body;
  final String authorName;
  final String authorRole;
  final DateTime createdAt;
  final String? imageUrl;
}
