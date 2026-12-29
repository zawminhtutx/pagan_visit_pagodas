import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/personal_transit.dart';
import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';

void main() {
  group('per-account local DB file', () {
    test('guest and accounts are separated', () {
      expect(
        LocalDb.databaseFileNameFor(''),
        'travel_note_local_guest.db',
      );
      expect(
        LocalDb.databaseFileNameFor('user-1'),
        'travel_note_local_user-1.db',
      );
      expect(
        LocalDb.databaseFileNameFor('a@example.com'),
        'travel_note_local_a_example_com.db',
      );
      expect(
        LocalDb.databaseFileNameFor('user-1'),
        isNot(LocalDb.databaseFileNameFor('user-2')),
      );
    });
  });

  group('personal transit line', () {
    test('round-trips through JSON for the local DB', () {
      const line = PersonalTransitLine(
        id: 'personal-1',
        cityId: 'yangon',
        name: 'My 99',
        mode: 'bus',
        stops: [
          PersonalTransitStop(
            name: 'Sule',
            latitude: 16.774,
            longitude: 96.158,
          ),
          PersonalTransitStop(
            name: 'Hledan',
            latitude: 16.826,
            longitude: 96.13,
          ),
        ],
      );
      final restored = PersonalTransitLine.fromJson(line.toJson());
      expect(restored.name, 'My 99');
      expect(restored.cityId, 'yangon');
      expect(restored.stops.length, 2);
      expect(restored.from, 'Sule');
      expect(restored.to, 'Hledan');
      expect(restored.line.length, 2);
    });

    test('stop editor text parses and reports bad lines', () {
      final stops = parsePersonalStopsText(
        'Sule, 16.774, 96.158\n\nHledan, 16.826, 96.130',
      );
      expect(stops.length, 2);
      expect(personalStopsToText(stops), contains('Sule'));
      expect(
        () => parsePersonalStopsText('Nowhere'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parsePersonalStopsText('Bad, 999, 96'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('saved shared location copy', () {
    test('copy gets a new local id and keeps origin reference', () {
      final copy = SavedLocalLocation.copyOfShared(
        name: 'Friend place',
        latitude: 16.8,
        longitude: 96.15,
        sharedId: 'shared-42',
        newId: 'local-copy-1',
      );
      expect(copy.id, 'local-copy-1');
      expect(copy.id, isNot('shared-42'));
      expect(copy.source, 'shared-copy');
      expect(copy.sourceId, 'shared-42');
      final restored = SavedLocalLocation.fromJson(copy.toJson());
      expect(restored.name, 'Friend place');
      expect(restored.sourceId, 'shared-42');
    });
  });

  group('offline transit cache JSON', () {
    test('YBS detail round-trips', () {
      final detail = YbsRouteDetail.fromJson({
        'id': 7,
        'from': 'A',
        'to': 'B',
        'stops': [
          {'name': 'A', 'latitude': 16.7, 'longitude': 96.1},
          {'name': 'B', 'latitude': 16.8, 'longitude': 96.2},
        ],
        'geometry': {
          'type': 'MultiLineString',
          'coordinates': [
            [
              [96.1, 16.7],
              [96.2, 16.8],
            ],
          ],
        },
      });
      final restored = YbsRouteDetail.fromJson(detail.toJson());
      expect(restored.id, 7);
      expect(restored.stops.length, 2);
      expect(restored.lines.single.length, 2);
      expect(restored.lines.single.first.latitude, 16.7);
    });

    test('transit detail round-trips', () {
      final detail = TransitRouteDetail.fromJson({
        'id': 'bts-sukhumvit',
        'mode': 'skytrain',
        'shortName': 'BTS',
        'nameEn': 'Sukhumvit Line',
        'from': 'Khu Khot',
        'to': 'Kheha',
        'stops': [
          {'id': 's1', 'nameEn': 'Siam', 'latitude': 13.74, 'longitude': 100.53},
          {'id': 's2', 'nameEn': 'Asok', 'latitude': 13.73, 'longitude': 100.56},
        ],
      });
      final restored = TransitRouteDetail.fromJson(detail.toJson());
      expect(restored.id, 'bts-sukhumvit');
      expect(restored.shortName, 'BTS');
      expect(restored.stops.length, 2);
      expect(restored.lines.single.length, 2);
    });
  });
}
