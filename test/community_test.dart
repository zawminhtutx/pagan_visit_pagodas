import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/community.dart';

void main() {
  test('RatingSummary parses average/count/myStars', () {
    final rating = RatingSummary.fromJson({
      'average': 4.5,
      'count': 12,
      'myStars': 5,
    });
    expect(rating.average, 4.5);
    expect(rating.count, 12);
    expect(rating.myStars, 5);
  });

  test('RatingSummary tolerates an empty / not-yet-live response', () {
    final rating = RatingSummary.fromJson(const {});
    expect(rating.average, 0);
    expect(rating.count, 0);
    expect(rating.myStars, isNull);
  });

  test('communityListFrom unwraps wrapped lists and rejects junk', () {
    expect(
      communityListFrom({
        'comments': [
          {'id': '1'},
        ],
      }, const ['comments']).single['id'],
      '1',
    );
    expect(communityListFrom(null, const ['comments']), isEmpty);
    expect(communityListFrom({'nope': 1}, const ['comments']), isEmpty);
  });

  test('CommunityComment marks own comment via author id', () {
    final comment = CommunityComment.fromJson({
      'id': 'c1',
      'author': {'id': 'u1', 'name': 'Zaw'},
      'text': 'Nice place',
    }, myUserId: 'u1');
    expect(comment.authorName, 'Zaw');
    expect(comment.isMine, isTrue);
  });

  test('CorrectionProposal defaults to pending and summarises changes', () {
    final proposal = CorrectionProposal.fromJson({
      'id': 'p1',
      'targetType': 'ybs_route',
      'targetId': '7',
      'changes': {'stopsNote': 'Stop moved', 'from': ''},
      'reason': 'Road works',
    });
    expect(proposal.status, 'pending');
    expect(proposal.changesSummary, 'stopsNote: Stop moved');
  });

  test('UserRecommendation parses nested author and stars', () {
    final item = UserRecommendation.fromJson({
      'id': 'r1',
      'user': {'name': 'May'},
      'text': 'Go at sunrise',
      'rating': 5,
    });
    expect(item.authorName, 'May');
    expect(item.stars, 5);
  });
}
