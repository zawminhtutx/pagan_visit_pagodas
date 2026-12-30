/// Developer-team feedback (POST /feedback, GET /me/feedback).
enum FeedbackCategory {
  error('ERROR'),
  ui('UI'),
  data('DATA'),
  other('OTHER');

  const FeedbackCategory(this.apiValue);

  /// Value sent to the backend `category` field.
  final String apiValue;

  static FeedbackCategory fromApi(String? raw) {
    final value = (raw ?? '').trim().toUpperCase();
    return FeedbackCategory.values.firstWhere(
      (category) => category.apiValue == value,
      orElse: () => FeedbackCategory.other,
    );
  }
}

class FeedbackItem {
  const FeedbackItem({
    required this.id,
    required this.category,
    required this.message,
    required this.status,
    this.createdAt,
    this.reply = '',
  });

  final String id;
  final FeedbackCategory category;
  final String message;

  /// Raw backend status, e.g. NEW / IN_PROGRESS / DONE / REJECTED.
  final String status;
  final DateTime? createdAt;

  /// Optional developer-team reply, when the backend provides one.
  final String reply;

  factory FeedbackItem.fromJson(Map<String, dynamic> json) => FeedbackItem(
    id: json['id']?.toString() ?? '',
    category: FeedbackCategory.fromApi(json['category']?.toString()),
    message: json['message']?.toString() ?? '',
    status: (json['status']?.toString() ?? 'NEW').toUpperCase(),
    createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    // Backend sends the developer reply as `adminNote`; without it the
    // admin's read/resolve note never showed under "my feedback".
    reply:
        json['adminNote']?.toString() ??
        json['reply']?.toString() ??
        json['adminReply']?.toString() ??
        json['response']?.toString() ??
        '',
  );
}
