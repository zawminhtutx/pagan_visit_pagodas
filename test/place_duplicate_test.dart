import 'package:bagan_pilgrimage/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PlaceDuplicate parses the duplicates contract', () {
    final duplicates = PlaceDuplicate.listFrom([
      {
        'id': 'place-1',
        'mmName': 'အာနန္ဒာ',
        'engName': 'Ananda',
        'kind': 'pagoda',
        'cityId': 'bagan',
        'latitude': 21.17,
        'longitude': 94.86,
        'distanceM': 120,
        'matchReasons': ['name', 'distance'],
      },
      'junk',
    ]);
    expect(duplicates, hasLength(1));
    expect(duplicates.single.displayName, 'အာနန္ဒာ');
    expect(duplicates.single.distanceLabel(isMy: true), '120 မီတာ');
    expect(duplicates.single.distanceLabel(isMy: false), '120 m');
    expect(duplicates.single.matchReasons, ['name', 'distance']);
  });

  test('distance label switches to km and tolerates unknown distance', () {
    const far = PlaceDuplicate(
      id: 'place-2',
      mmName: '',
      engName: 'Far Place',
      kind: 'other',
      cityId: 'bagan',
      distanceM: 1500,
    );
    expect(far.displayName, 'Far Place');
    expect(far.distanceLabel(isMy: false), '1.5 km');

    const unknown = PlaceDuplicate(
      id: 'place-3',
      mmName: 'နေရာ',
      engName: '',
      kind: 'other',
      cityId: 'bagan',
    );
    expect(unknown.distanceLabel(isMy: true), '');
    expect(PlaceDuplicate.listFrom(null), isEmpty);
  });

  test('report reasons carry the API values and Burmese labels', () {
    expect(
      [for (final reason in PlaceReportReason.values) reason.apiValue],
      ['spam', 'duplicate', 'wrong_info', 'inappropriate', 'other'],
    );
    expect(
      PlaceReportReason.duplicate.label(isMy: true),
      'နေရာထပ်နေသည်',
    );
    expect(PlaceReportReason.spam.label(isMy: false), 'Spam');
  });
}
