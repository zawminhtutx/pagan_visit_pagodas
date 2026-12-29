/// A place post / review (နေရာပို့စ်) from the TravelNote backend:
/// why a shared place is worth visiting, with photos, likes and comments.
class PlaceReview {
  const PlaceReview({
    required this.id,
    required this.placeId,
    required this.authorId,
    required this.authorName,
    required this.authorAvatar,
    required this.text,
    required this.images,
    required this.rating,
    required this.likeCount,
    required this.commentCount,
    required this.likedByMe,
    this.reaction = '',
    required this.createdAt,
  });

  factory PlaceReview.fromJson(Map<String, dynamic> json) => PlaceReview(
    id: json['id']?.toString() ?? '',
    placeId: json['placeId']?.toString() ?? '',
    authorId: json['authorId']?.toString() ?? '',
    authorName: json['authorName']?.toString() ?? '',
    authorAvatar: json['authorAvatar']?.toString() ?? '',
    text: json['text']?.toString() ?? '',
    images: [
      for (final item in json['images'] as List? ?? const []) item.toString(),
    ],
    rating: (json['rating'] as num?)?.toInt(),
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
    likedByMe: json['likedByMe'] == true,
    reaction: json['likedByMe'] == true
        ? ((json['reaction']?.toString().isNotEmpty ?? false)
              ? json['reaction'].toString()
              : '👍')
        : '',
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
        DateTime.now(),
  );

  final String id;
  final String placeId;
  final String authorId;
  final String authorName;
  final String authorAvatar;
  final String text;
  final List<String> images;
  final int? rating;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;
  final String reaction;
  final DateTime createdAt;

  PlaceReview copyWith({
    int? likeCount,
    int? commentCount,
    bool? likedByMe,
    String? reaction,
  }) =>
      PlaceReview(
        id: id,
        placeId: placeId,
        authorId: authorId,
        authorName: authorName,
        authorAvatar: authorAvatar,
        text: text,
        images: images,
        rating: rating,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        likedByMe: likedByMe ?? this.likedByMe,
        reaction: reaction ?? this.reaction,
        createdAt: createdAt,
      );
}

class PlaceReviewComment {
  const PlaceReviewComment({
    required this.id,
    required this.reviewId,
    required this.authorId,
    required this.authorName,
    required this.authorAvatar,
    required this.text,
    required this.createdAt,
  });

  factory PlaceReviewComment.fromJson(Map<String, dynamic> json) =>
      PlaceReviewComment(
        id: json['id']?.toString() ?? '',
        reviewId: json['reviewId']?.toString() ?? '',
        authorId: json['authorId']?.toString() ?? '',
        authorName: json['authorName']?.toString() ?? '',
        authorAvatar: json['authorAvatar']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        createdAt:
            DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
      );

  final String id;
  final String reviewId;
  final String authorId;
  final String authorName;
  final String authorAvatar;
  final String text;
  final DateTime createdAt;
}
