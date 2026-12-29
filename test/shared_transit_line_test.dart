import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/personal_transit.dart';

void main() {
  const stops = [
    PersonalTransitStop(name: 'Sule', latitude: 16.774, longitude: 96.158),
    PersonalTransitStop(name: 'Hledan', latitude: 16.829, longitude: 96.13),
  ];

  test('shared line parses server payload', () {
    final line = SharedTransitLine.fromJson({
      'id': 'srv-1',
      'clientId': 'personal-1',
      'cityId': 'yangon',
      'name': 'YBS 36',
      'mode': 'bus',
      'colorValue': 0xFFC35A47,
      'stops': [for (final stop in stops) stop.toJson()],
      'visibility': 'FRIENDS',
      'authorId': 'user-1',
      'authorName': 'Zaw',
    });
    expect(line.visibility, 'FRIENDS');
    expect(line.authorName, 'Zaw');
    expect(line.from, 'Sule');
    expect(line.to, 'Hledan');
    expect(line.stops, hasLength(2));
  });

  test('saving a shared line makes an editable local copy', () {
    const shared = SharedTransitLine(
      id: 'srv-1',
      clientId: 'personal-1',
      cityId: 'yangon',
      name: 'YBS 36',
      stops: stops,
      authorName: 'Zaw',
    );
    final copy = shared.toPersonalCopy(newId: 'personal-copy');
    expect(copy.id, 'personal-copy');
    expect(copy.cityId, 'yangon');
    expect(copy.stops, hasLength(2));
    expect(copy.copiedFromId, 'srv-1');
    expect(copy.copiedFromName, 'Zaw');
    expect(copy.isShared, isFalse);
  });

  test('personal line share state round-trips through local JSON', () {
    const line = PersonalTransitLine(
      id: 'personal-1',
      cityId: 'yangon',
      name: 'YBS 36',
      stops: stops,
      sharedId: 'srv-1',
      sharedVisibility: 'PUBLIC',
      sharedDirty: true,
    );
    final restored = PersonalTransitLine.fromJson(line.toJson());
    expect(restored.isShared, isTrue);
    expect(restored.sharedId, 'srv-1');
    expect(restored.sharedVisibility, 'PUBLIC');
    expect(restored.sharedDirty, isTrue);

    final withdrawn = restored.copyWith(clearShared: true);
    expect(withdrawn.isShared, isFalse);
    expect(withdrawn.sharedDirty, isFalse);
  });

  test('old local JSON without share fields still loads unshared', () {
    final line = PersonalTransitLine.fromJson({
      'id': 'personal-old',
      'cityId': 'yangon',
      'name': 'Old line',
      'stops': [for (final stop in stops) stop.toJson()],
    });
    expect(line.isShared, isFalse);
    expect(line.copiedFromId, isEmpty);
  });
}
