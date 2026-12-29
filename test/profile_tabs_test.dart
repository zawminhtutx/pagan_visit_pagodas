import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profile timeline has two tab rows in order', () {
    final source =
        File('lib/screens/settings/profile_page.dart').readAsStringSync();
    final row1 = source.indexOf('_ProfileTab.friends');
    final about = source.indexOf('_ProfileTab.about');
    final clips = source.indexOf('_ProfileTab.clips');
    final photos = source.indexOf('_ProfileTab.photos');
    final personal = source.indexOf('_ProfileTab.personal');
    final records = source.indexOf('_ProfileTab.records,');
    final trips = source.indexOf('_ProfileTab.trips,');
    expect(row1, lessThan(about));
    expect(about, lessThan(clips));
    expect(clips, lessThan(photos));
    expect(photos, lessThan(personal));
    expect(personal, lessThan(records));
    expect(records, lessThan(trips));
    // Each tab maps to its content.
    for (final tab in [
      '_friendsTab()',
      '_aboutTab()',
      '_reelsTab()',
      '_photosTab()',
      '_bioTab()',
      '_postsTab()',
      '_eventsTab()',
    ]) {
      expect(source, contains(tab));
    }
  });
}
