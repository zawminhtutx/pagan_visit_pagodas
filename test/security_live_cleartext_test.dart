import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/live_share.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('private live share is refused, never widened to public', () async {
    await expectLater(
      LiveShare.instance.start(
        title: 't',
        mode: 'WALK',
        visibility: PostVisibility.private,
      ),
      throwsA(isA<ApiException>()),
    );
    expect(LiveShare.instance.isSharing, isFalse);
    expect(LiveShare.instance.visibility, isNot(PostVisibility.public));
  });
}
