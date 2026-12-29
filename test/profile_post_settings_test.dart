import 'package:flutter_test/flutter_test.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/screens/settings/profile_page.dart';

void main() {
  test('all-posts filter is distinct from public visibility', () {
    expect(profilePostFilterLabel(null), 'ပို့စ်အားလုံး');
    expect(profilePostFilterLabel(PostVisibility.public), 'အများပြည်သူ');
    expect(profilePostFilterLabel(PostVisibility.friends), 'သူငယ်ချင်း');
    expect(profilePostFilterLabel(PostVisibility.private), 'ကိုယ်ပိုင်');
  });

  test('null filter matches every post, visibility filter is exact', () {
    for (final visibility in PostVisibility.values) {
      expect(profilePostMatchesFilter(visibility, null), isTrue);
      expect(profilePostMatchesFilter(visibility, visibility), isTrue);
    }
    expect(
      profilePostMatchesFilter(
        PostVisibility.private,
        PostVisibility.friends,
      ),
      isFalse,
    );
    expect(
      profilePostMatchesFilter(PostVisibility.public, PostVisibility.private),
      isFalse,
    );
  });
}
