class Rating {
  const Rating({required this.average, required this.count});

  final double average;
  final int count;

  factory Rating.fromJson(Map<String, dynamic> json) {
    return Rating(
      average: (json['average'] as num?)?.toDouble() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {'average': average, 'count': count};
}

class Comment {
  const Comment({
    required this.id,
    required this.authorName,
    required this.content,
    required this.stars,
    required this.createdAt,
    this.authorAvatarUrl,
    this.replies = const [],
  });

  final String id;
  final String authorName;
  final String? authorAvatarUrl;
  final String content;
  final int stars;
  final DateTime createdAt;
  final List<Comment> replies;

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: json['id'] as String,
      authorName: json['authorName'] as String,
      authorAvatarUrl: json['authorAvatarUrl'] as String?,
      content: json['content'] as String,
      stars: (json['stars'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String),
      replies: (json['replies'] as List? ?? const []).map((e) => Comment.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'authorName': authorName,
        'authorAvatarUrl': authorAvatarUrl,
        'content': content,
        'stars': stars,
        'createdAt': createdAt.toIso8601String(),
        'replies': replies.map((e) => e.toJson()).toList(),
      };
}
