import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/feedback.dart';

void main() {
  group('FeedbackCategory', () {
    test('api values match the backend contract', () {
      expect(FeedbackCategory.error.apiValue, 'ERROR');
      expect(FeedbackCategory.ui.apiValue, 'UI');
      expect(FeedbackCategory.data.apiValue, 'DATA');
      expect(FeedbackCategory.other.apiValue, 'OTHER');
    });

    test('fromApi is case-insensitive and defaults to other', () {
      expect(FeedbackCategory.fromApi('ui'), FeedbackCategory.ui);
      expect(FeedbackCategory.fromApi(' DATA '), FeedbackCategory.data);
      expect(FeedbackCategory.fromApi('nope'), FeedbackCategory.other);
      expect(FeedbackCategory.fromApi(null), FeedbackCategory.other);
    });
  });

  test('FeedbackItem parses backend rows tolerantly', () {
    final item = FeedbackItem.fromJson({
      'id': 7,
      'category': 'error',
      'message': 'Map does not load',
      'status': 'in_progress',
      'createdAt': '2026-12-28T10:00:00Z',
      'adminReply': 'Looking into it',
    });
    expect(item.id, '7');
    expect(item.category, FeedbackCategory.error);
    expect(item.status, 'IN_PROGRESS');
    expect(item.createdAt, isNotNull);
    expect(item.reply, 'Looking into it');

    final bare = FeedbackItem.fromJson(const {});
    expect(bare.category, FeedbackCategory.other);
    expect(bare.status, 'NEW');
    expect(bare.createdAt, isNull);
  });
}
