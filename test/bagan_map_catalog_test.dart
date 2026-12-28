import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/services/bagan_map_catalog.dart';

String catalogSource({String placeName = 'Thambula Temple'}) => jsonEncode({
  'Tbl_BaganMapInfoData': [
    {
      'Id': 'place-1',
      'PagodaMmName': 'သမ္ဘူလ',
      'PagodaEngName': placeName,
      'Latitude': 21.1632,
      'Longitude': 94.9041,
    },
    {
      'Id': 'place-2',
      'PagodaMmName': 'အာနန္ဒာ',
      'PagodaEngName': 'Ananda Temple',
      'Latitude': 21.1707,
      'Longitude': 94.8679,
    },
  ],
  'Tbl_BaganMapInfoDetailData': [
    {'Id': 'place-1', 'Description': 'First place'},
    {'Id': 'place-2', 'Description': null},
  ],
  'Tbl_TravelRouteListData': [
    {
      'TravelRouteId': 'route-1',
      'TravelRouteName': 'Route 1',
      'TravelRouteDescription': 'Morning route',
      'PagodaList': ['place-1', 'place-2'],
    },
  ],
});

void main() {
  group('parseBaganMapCatalog', () {
    test('parses the bundled BaganMap.json shape', () {
      final data = parseBaganMapCatalog(catalogSource());
      expect(data.places, hasLength(2));
      expect(data.places.first.engName, 'Thambula Temple');
      expect(data.places.first.description, 'First place');
      expect(data.places.first.cityId, 'bagan');
      expect(data.routes.single.placeIds, ['place-1', 'place-2']);
    });

    test('rejects payloads that must not replace a good cache', () {
      expect(() => parseBaganMapCatalog('not json'), throwsFormatException);
      expect(() => parseBaganMapCatalog('[]'), throwsFormatException);
      expect(
        () => parseBaganMapCatalog('{"Tbl_BaganMapInfoData": []}'),
        throwsFormatException,
      );
      final duplicate = jsonDecode(catalogSource()) as Map<String, dynamic>;
      (duplicate['Tbl_BaganMapInfoData'] as List).add(
        (duplicate['Tbl_BaganMapInfoData'] as List).first,
      );
      expect(
        () => parseBaganMapCatalog(jsonEncode(duplicate)),
        throwsFormatException,
      );
      final badCoordinate = jsonDecode(catalogSource())
          as Map<String, dynamic>;
      ((badCoordinate['Tbl_BaganMapInfoData'] as List).first
          as Map)['Latitude'] = 'north';
      expect(
        () => parseBaganMapCatalog(jsonEncode(badCoordinate)),
        throwsFormatException,
      );
    });
  });

  group('baganMapCatalogNeedsDownload', () {
    const cached = BaganMapCatalogMeta(version: '3', etag: '"abc"');

    test('no cache always downloads (first install)', () {
      expect(
        baganMapCatalogNeedsDownload(
          cached: null,
          remote: const BaganMapCatalogMeta(version: '3', etag: '"abc"'),
        ),
        isTrue,
      );
    });

    test('same etag or version skips the download', () {
      expect(
        baganMapCatalogNeedsDownload(
          cached: cached,
          remote: const BaganMapCatalogMeta(version: '3', etag: '"abc"'),
        ),
        isFalse,
      );
      expect(
        baganMapCatalogNeedsDownload(
          cached: const BaganMapCatalogMeta(version: '3'),
          remote: const BaganMapCatalogMeta(version: '3', etag: '"xyz"'),
        ),
        isFalse,
      );
    });

    test('changed etag or version downloads', () {
      expect(
        baganMapCatalogNeedsDownload(
          cached: cached,
          remote: const BaganMapCatalogMeta(version: '4', etag: '"xyz"'),
        ),
        isTrue,
      );
      expect(
        baganMapCatalogNeedsDownload(
          cached: const BaganMapCatalogMeta(version: '3'),
          remote: const BaganMapCatalogMeta(version: '4'),
        ),
        isTrue,
      );
    });
  });

  group('BaganMapCatalogStore + sync', () {
    late Directory dir;
    late BaganMapCatalogStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('bagan_catalog_test');
      store = BaganMapCatalogStore(directoryProvider: () async => dir);
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    Future<CachedBaganMapCatalog> seedCache() async {
      await store.save(
        meta: const BaganMapCatalogMeta(
          version: '3',
          etag: '"abc"',
          placeCount: 2,
        ),
        source: catalogSource(),
      );
      return (await store.load())!;
    }

    test('save/load round-trips and leaves no temp file', () async {
      final cached = await seedCache();
      expect(cached.meta.version, '3');
      expect(cached.data.places, hasLength(2));
      expect(
        await File('${dir.path}/${BaganMapCatalogStore.fileName}.tmp')
            .exists(),
        isFalse,
      );
    });

    test('invalid save throws and keeps the old cache', () async {
      await seedCache();
      await expectLater(
        store.save(
          meta: const BaganMapCatalogMeta(version: '4'),
          source: '{"broken": true}',
        ),
        throwsFormatException,
      );
      expect((await store.load())!.meta.version, '3');
    });

    test('corrupt cache file loads as null (bundled fallback)', () async {
      await File(
        '${dir.path}/${BaganMapCatalogStore.fileName}',
      ).writeAsString('not an envelope');
      expect(await store.load(), isNull);
    });

    test('unchanged version skips the download entirely', () async {
      final cached = await seedCache();
      var downloads = 0;
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async =>
            const BaganMapCatalogMeta(version: '3', etag: '"abc"'),
        download: ({String? etag}) async {
          downloads++;
          return null;
        },
      );
      final result = await sync.sync(cached: cached);
      expect(result.outcome, BaganMapSyncOutcome.unchanged);
      expect(downloads, 0);
    });

    test('changed version downloads, validates and replaces cache', () async {
      final cached = await seedCache();
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async => const BaganMapCatalogMeta(
          version: '4',
          etag: '"xyz"',
          placeCount: 2,
        ),
        download: ({String? etag}) async {
          expect(etag, '"abc"');
          return BaganMapCatalogDownload(
            source: catalogSource(placeName: 'Renamed Temple'),
            etag: '"xyz"',
          );
        },
      );
      final result = await sync.sync(cached: cached);
      expect(result.outcome, BaganMapSyncOutcome.updated);
      expect(result.data!.places.first.engName, 'Renamed Temple');
      final stored = await store.load();
      expect(stored!.meta.version, '4');
      expect(stored.meta.etag, '"xyz"');
    });

    test('invalid download fails soft and keeps the old cache', () async {
      final cached = await seedCache();
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async =>
            const BaganMapCatalogMeta(version: '4', etag: '"xyz"'),
        download: ({String? etag}) async =>
            const BaganMapCatalogDownload(source: '<html>error</html>'),
      );
      final result = await sync.sync(cached: cached);
      expect(result.outcome, BaganMapSyncOutcome.failed);
      expect(result.data!.places.first.engName, 'Thambula Temple');
      expect((await store.load())!.meta.version, '3');
    });

    test('place-count mismatch is rejected', () async {
      final cached = await seedCache();
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async => const BaganMapCatalogMeta(
          version: '4',
          etag: '"xyz"',
          placeCount: 99,
        ),
        download: ({String? etag}) async =>
            BaganMapCatalogDownload(source: catalogSource(), etag: '"xyz"'),
      );
      final result = await sync.sync(cached: cached);
      expect(result.outcome, BaganMapSyncOutcome.failed);
      expect((await store.load())!.meta.version, '3');
    });

    test('304 keeps data and refreshes stored metadata', () async {
      final cached = await seedCache();
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async =>
            const BaganMapCatalogMeta(version: '4', etag: '"xyz"'),
        download: ({String? etag}) async => null, // 304 for our etag
      );
      final result = await sync.sync(cached: cached);
      expect(result.outcome, BaganMapSyncOutcome.unchanged);
      expect((await store.load())!.meta.version, '4');
    });

    test('version endpoint failure falls back to conditional download',
        () async {
      final cached = await seedCache();
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async => throw const HttpException('404'),
        download: ({String? etag}) async {
          expect(etag, '"abc"');
          return null; // 304
        },
      );
      final result = await sync.sync(cached: cached);
      expect(result.outcome, BaganMapSyncOutcome.unchanged);
      expect((await store.load())!.meta.version, '3');
    });

    test('first install downloads with no cache', () async {
      final sync = BaganMapCatalogSync(
        store: store,
        fetchVersion: () async => const BaganMapCatalogMeta(
          version: '1',
          etag: '"one"',
          placeCount: 2,
        ),
        download: ({String? etag}) async {
          expect(etag, isNull);
          return BaganMapCatalogDownload(
            source: catalogSource(),
            etag: '"one"',
          );
        },
      );
      final result = await sync.sync();
      expect(result.outcome, BaganMapSyncOutcome.updated);
      expect((await store.load())!.meta.version, '1');
    });
  });
}
