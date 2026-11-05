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

/// [Rating] plus a 1-5 star breakdown (count of ratings at each score) —
/// everything [RecipeService.getRatingStats] computes from one fetch of a
/// recipe's `RecipeRating` rows, since the backend has no aggregate endpoint.
class RecipeRatingStats {
  const RecipeRatingStats({required this.rating, required this.breakdown});

  final Rating rating;

  /// Score (1-5) -> how many ratings had that score.
  final Map<int, int> breakdown;

  static const empty = RecipeRatingStats(rating: Rating(average: 0, count: 0), breakdown: {});
}

/// The signed-in customer's own `RecipeRating` row for a recipe, if any —
/// carries the rating's id so [RecipeService.submitRating] can PUT an update
/// instead of POSTing a duplicate (the backend rejects a second rating for
/// the same recipe/customer pair).
class MyRecipeRating {
  const MyRecipeRating({required this.id, required this.score});

  final String id;
  final int score;
}

/// The commenter's display info, mirroring the backend's `UserSummaryResponse`
/// (`user` field nested in `RecipeCommentResponse`): `id`, `avatar_url`, `full_name`.
class CommentAuthor {
  const CommentAuthor({required this.id, this.avatarUrl, this.fullName});

  final String id;
  final String? avatarUrl;
  final String? fullName;

  factory CommentAuthor.fromJson(Map<String, dynamic> json) {
    return CommentAuthor(
      id: json['id'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String?,
      fullName: json['full_name'] as String?,
    );
  }
}

/// Mirrors the backend's `RecipeCommentResponse`, including the nested `user`
/// summary (name/avatar) alongside the raw `userId`.
/// [replies] is filled in by [RecipeService.getComments], which groups the
/// flat `parentId`-linked rows the backend returns into a tree.
class Comment {
  const Comment({
    required this.id,
    required this.recipeId,
    required this.userId,
    required this.content,
    required this.createdAt,
    this.parentId,
    this.updatedAt,
    this.isMine = false,
    this.author,
    this.replies = const [],
  });

  final String id;
  final String recipeId;
  final String userId;
  final String content;
  final DateTime createdAt;
  final String? parentId;
  final DateTime? updatedAt;
  final bool isMine;
  final CommentAuthor? author;
  final List<Comment> replies;

  factory Comment.fromJson(Map<String, dynamic> json, {String myUserId = ''}) {
    final userId = json['userId'] as String? ?? '';
    final createdAtRaw = json['createdAt'] as String?;
    final updatedAtRaw = json['updatedAt'] as String?;
    final userJson = json['user'] as Map<String, dynamic>?;
    return Comment(
      id: json['id'] as String? ?? '',
      recipeId: json['recipeId'] as String? ?? '',
      userId: userId,
      content: json['content'] as String? ?? '',
      createdAt: createdAtRaw != null ? DateTime.tryParse(createdAtRaw) ?? DateTime.now() : DateTime.now(),
      parentId: json['parentId'] as String?,
      updatedAt: updatedAtRaw != null ? DateTime.tryParse(updatedAtRaw) : null,
      isMine: myUserId.isNotEmpty && userId == myUserId,
      author: userJson != null ? CommentAuthor.fromJson(userJson) : null,
    );
  }

  Comment copyWith({List<Comment>? replies}) {
    return Comment(
      id: id,
      recipeId: recipeId,
      userId: userId,
      content: content,
      createdAt: createdAt,
      parentId: parentId,
      updatedAt: updatedAt,
      isMine: isMine,
      author: author,
      replies: replies ?? this.replies,
    );
  }
}
