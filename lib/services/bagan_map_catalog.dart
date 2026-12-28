import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/models/bagan_data.dart';
import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/travel_route.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

/// Server-first Bagan catalog (`BaganMap.json` shape).
///
/// The bundled `BaganMap.json` asset (328,667 bytes) stays in the app as the
/// first-install / offline fallback only. On launch the app uses the cached
/// server copy immediately when one exists, then checks
/// `GET /catalog/bagan-map/version` in the background and downloads
/// `GET /catalog/bagan-map` only when the version/ETag changed. A download
/// is validated with [parseBaganMapCatalog] before it may replace the cache,
/// and every failure keeps the previous cache (or the bundled asset), so
/// explore/map/places keep working fully offline with no error UI.
///
/// This lives in its own file (instead of `api_client.dart`) so it does not
/// collide with the open PRs that touch the API client; it still uses the
/// same configured API base URL as the rest of the app.

/// Identity of one catalog revision, from the version endpoint, the
/// download response headers, or the on-device cache metadata.
class BaganMapCatalogMeta {
  const BaganMapCatalogMeta({
    this.version = '',
    this.etag = '',
    this.updatedAt = '',
    this.placeCount = 0,
  });

  factory BaganMapCatalogMeta.fromJson(Map<String, dynamic> json) {
    final rawCount = json['placeCount'];
    return BaganMapCatalogMeta(
      version: json['version']?.toString() ?? '',
      etag: json['etag']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
      placeCount: rawCount is num
          ? rawCount.toInt()
          : int.tryParse(rawCount?.toString() ?? '') ?? 0,
    );
  }

  final String version;
  final String etag;
  final String updatedAt;
  final int placeCount;

  bool get hasIdentity => version.isNotEmpty || etag.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'version': version,
    'etag': etag,
    'updatedAt': updatedAt,
    'placeCount': placeCount,
  };
}

/// Whether the cached copy must be replaced by the server's [remote]
/// revision. ETag wins when both sides have one, then version; with no
/// comparable identity on either side we download once and let the
/// conditional request (304) and the saved metadata settle it.
bool baganMapCatalogNeedsDownload({
  required BaganMapCatalogMeta? cached,
  required BaganMapCatalogMeta remote,
}) {
  if (cached == null) return true;
  if (cached.etag.isNotEmpty && remote.etag.isNotEmpty) {
    return cached.etag != remote.etag;
  }
  if (cached.version.isNotEmpty && remote.version.isNotEmpty) {
    return cached.version != remote.version;
  }
  return true;
}

/// Parses and validates a catalog document in the bundled `BaganMap.json`
/// shape. Throws [FormatException] on anything unexpected, so a truncated
/// or wrong-shaped download can never replace a good cache. The row checks
/// mirror the strict casts in [Pagoda.fromJson] / [TravelRoute.fromJson].
BaganData parseBaganMapCatalog(String source) {
  final decoded = jsonDecode(source);
  if (decoded is! Map) {
    throw const FormatException('Bagan catalog is not a JSON object');
  }
  final json = Map<String, dynamic>.from(decoded);

  List<dynamic> rows(String key) {
    final value = json[key];
    if (value is! List) {
      throw FormatException('Bagan catalog is missing list "$key"');
    }
    return value;
  }

  Map<String, dynamic> row(dynamic raw, String key) {
    if (raw is! Map) {
      throw FormatException('Bagan catalog row in "$key" is not an object');
    }
    return Map<String, dynamic>.from(raw);
  }

  String text(Map<String, dynamic> item, String field) {
    final value = item[field];
    if (value is! String) {
      throw FormatException('Bagan catalog field "$field" is not a string');
    }
    return value;
  }

  final descriptions = <String, String?>{};
  for (final raw in rows('Tbl_BaganMapInfoDetailData')) {
    final item = row(raw, 'Tbl_BaganMapInfoDetailData');
    final description = item['Description'];
    if (description != null && description is! String) {
      throw const FormatException(
        'Bagan catalog field "Description" is not a string',
      );
    }
    descriptions[text(item, 'Id')] = description as String?;
  }

  final placeRows = rows('Tbl_BaganMapInfoData');
  if (placeRows.isEmpty) {
    throw const FormatException('Bagan catalog has no places');
  }
  final seenIds = <String>{};
  final places = <Pagoda>[];
  for (final raw in placeRows) {
    final item = row(raw, 'Tbl_BaganMapInfoData');
    final id = text(item, 'Id');
    text(item, 'PagodaMmName');
    text(item, 'PagodaEngName');
    for (final field in const ['Latitude', 'Longitude']) {
      final value = item[field];
      if (value != null && value is! num) {
        throw FormatException('Bagan catalog field "$field" is not a number');
      }
    }
    final latitude = (item['Latitude'] as num?)?.toDouble();
    final longitude = (item['Longitude'] as num?)?.toDouble();
    if ((latitude != null && (latitude < -90 || latitude > 90)) ||
        (longitude != null && (longitude < -180 || longitude > 180))) {
      throw const FormatException('Bagan catalog coordinate out of range');
    }
    if (id.isEmpty || !seenIds.add(id)) {
      throw const FormatException('Bagan catalog has a duplicate place id');
    }
    places.add(Pagoda.fromJson(item, descriptions[id], cityId: 'bagan'));
  }

  final routes = <TravelRoute>[];
  for (final raw in rows('Tbl_TravelRouteListData')) {
    final item = row(raw, 'Tbl_TravelRouteListData');
    text(item, 'TravelRouteId');
    text(item, 'TravelRouteName');
    text(item, 'TravelRouteDescription');
    final placeIds = item['PagodaList'];
    if (placeIds is! List || placeIds.any((id) => id is! String)) {
      throw const FormatException(
        'Bagan catalog field "PagodaList" is not a list of strings',
      );
    }
    routes.add(TravelRoute.fromJson(item, cityId: 'bagan'));
  }

  return BaganData(places: places, routes: routes);
}

/// One validated cached catalog: its metadata, the exact downloaded source,
/// and the parsed data.
class CachedBaganMapCatalog {
  const CachedBaganMapCatalog({
    required this.meta,
    required this.source,
    required this.data,
  });

  final BaganMapCatalogMeta meta;
  final String source;
  final BaganData data;
}

/// On-device cache for the server catalog, next to the existing
/// `city_catalogs.json` in the app documents directory. Metadata and source
/// live in one envelope file that is replaced atomically (write temp file,
/// then rename), so a crash mid-write can never leave metadata describing
/// different data than the file holds.
class BaganMapCatalogStore {
  BaganMapCatalogStore({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationDocumentsDirectory;

  static final BaganMapCatalogStore instance = BaganMapCatalogStore();

  static const fileName = 'bagan_map_catalog.json';

  final Future<Directory> Function() _directoryProvider;

  Future<File> _file() async {
    final dir = await _directoryProvider();
    return File('${dir.path}/$fileName');
  }

  /// The cached catalog, or null when there is none or it does not parse
  /// (callers then fall back to the bundled asset).
  Future<CachedBaganMapCatalog?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final envelope = Map<String, dynamic>.from(decoded);
      final source = envelope['source'];
      final rawMeta = envelope['meta'];
      if (source is! String || rawMeta is! Map) return null;
      return CachedBaganMapCatalog(
        meta: BaganMapCatalogMeta.fromJson(
          Map<String, dynamic>.from(rawMeta),
        ),
        source: source,
        data: parseBaganMapCatalog(source),
      );
    } catch (_) {
      return null;
    }
  }

  /// Validates [source] again before persisting, then replaces the cache
  /// atomically. Throws (leaving the old cache untouched) on bad data.
  Future<void> save({
    required BaganMapCatalogMeta meta,
    required String source,
  }) async {
    parseBaganMapCatalog(source);
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({'meta': meta.toJson(), 'source': source}),
      flush: true,
    );
    try {
      await temp.rename(file.path);
    } on FileSystemException {
      // Some platforms refuse to rename over an existing file.
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    }
  }
}

/// A downloaded catalog body plus the identity headers that came with it.
class BaganMapCatalogDownload {
  const BaganMapCatalogDownload({
    required this.source,
    this.etag = '',
    this.version = '',
  });

  final String source;
  final String etag;
  final String version;
}

/// Thin HTTP client for the two catalog endpoints. Public endpoints: no
/// auth header, same base URL / user agent / timeout as `ApiClient`.
class BaganMapCatalogApi {
  BaganMapCatalogApi({
    http.Client? client,
    String Function()? baseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlProvider =
           baseUrlProvider ?? (() => AppSettings.instance.apiBaseUrl);

  static final BaganMapCatalogApi instance = BaganMapCatalogApi();

  final http.Client _client;
  final String Function() _baseUrlProvider;

  Uri _uri(String path) {
    final base = _baseUrlProvider().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) throw StateError('API base URL is not configured');
    return Uri.parse('$base$path');
  }

  Map<String, String> _headers({String? etag}) => {
    'Accept': 'application/json',
    'User-Agent': 'com.baganpilgrimage.bagan_pilgrimage',
    if (etag != null && etag.isNotEmpty) 'If-None-Match': etag,
  };

  Future<BaganMapCatalogMeta> fetchVersion() async {
    final response = await _client
        .get(_uri('/catalog/bagan-map/version'), headers: _headers())
        .timeout(const Duration(seconds: 50));
    if (response.statusCode != 200) {
      throw HttpException(
        'Catalog version check failed (${response.statusCode})',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const FormatException('Catalog version is not a JSON object');
    }
    return BaganMapCatalogMeta.fromJson(Map<String, dynamic>.from(decoded));
  }

  /// Downloads the full catalog, or returns null on 304 (the [etag] we sent
  /// is still current). Throws on any other failure.
  Future<BaganMapCatalogDownload?> download({String? etag}) async {
    final response = await _client
        .get(_uri('/catalog/bagan-map'), headers: _headers(etag: etag))
        .timeout(const Duration(seconds: 50));
    if (response.statusCode == 304) return null;
    if (response.statusCode != 200) {
      throw HttpException('Catalog download failed (${response.statusCode})');
    }
    return BaganMapCatalogDownload(
      source: utf8.decode(response.bodyBytes),
      etag: response.headers['etag'] ?? '',
      version:
          response.headers['x-catalog-version'] ??
          response.headers['x-version'] ??
          '',
    );
  }
}

enum BaganMapSyncOutcome { unchanged, updated, failed }

class BaganMapSyncResult {
  const BaganMapSyncResult(this.outcome, this.data);

  final BaganMapSyncOutcome outcome;

  /// Data to use now: the fresh download, the existing cache, or (on
  /// failure) whatever cache there was — null only when there is no cache.
  final BaganData? data;
}

/// Background version-check + conditional download. Never throws: every
/// failure (offline, old backend without the endpoints, invalid payload)
/// reports [BaganMapSyncOutcome.failed] and leaves the cache as it was.
class BaganMapCatalogSync {
  BaganMapCatalogSync({
    required BaganMapCatalogStore store,
    required Future<BaganMapCatalogMeta> Function() fetchVersion,
    required Future<BaganMapCatalogDownload?> Function({String? etag})
    download,
  }) : _store = store,
       _fetchVersion = fetchVersion,
       _download = download;

  static final BaganMapCatalogSync instance = BaganMapCatalogSync(
    store: BaganMapCatalogStore.instance,
    fetchVersion: BaganMapCatalogApi.instance.fetchVersion,
    download: BaganMapCatalogApi.instance.download,
  );

  final BaganMapCatalogStore _store;
  final Future<BaganMapCatalogMeta> Function() _fetchVersion;
  final Future<BaganMapCatalogDownload?> Function({String? etag}) _download;

  Future<BaganMapSyncResult> sync({CachedBaganMapCatalog? cached}) async {
    try {
      BaganMapCatalogMeta? remote;
      try {
        remote = await _fetchVersion();
      } catch (_) {
        // Version endpoint unreachable (offline blip, older backend): fall
        // through to a conditional download, which is still body-free when
        // the server answers 304 to our cached ETag.
        remote = null;
      }
      if (remote != null &&
          cached != null &&
          !baganMapCatalogNeedsDownload(cached: cached.meta, remote: remote)) {
        return BaganMapSyncResult(BaganMapSyncOutcome.unchanged, cached.data);
      }

      final download = await _download(etag: cached?.meta.etag);
      if (download == null) {
        // 304: our copy is current. Refresh the stored metadata so the
        // next launch can skip the download by version/ETag alone.
        if (cached == null) {
          return const BaganMapSyncResult(BaganMapSyncOutcome.failed, null);
        }
        if (remote != null && remote.hasIdentity) {
          await _store.save(
            meta: BaganMapCatalogMeta(
              version: remote.version.isNotEmpty
                  ? remote.version
                  : cached.meta.version,
              etag: remote.etag.isNotEmpty ? remote.etag : cached.meta.etag,
              updatedAt: remote.updatedAt,
              placeCount: cached.data.places.length,
            ),
            source: cached.source,
          );
        }
        return BaganMapSyncResult(BaganMapSyncOutcome.unchanged, cached.data);
      }

      // Validate before touching the cache: a bad payload keeps the old one.
      final data = parseBaganMapCatalog(download.source);
      if (remote != null &&
          remote.placeCount > 0 &&
          data.places.length != remote.placeCount) {
        throw const FormatException(
          'Bagan catalog place count does not match the version check',
        );
      }
      await _store.save(
        meta: BaganMapCatalogMeta(
          version: download.version.isNotEmpty
              ? download.version
              : remote?.version ?? '',
          etag: download.etag.isNotEmpty ? download.etag : remote?.etag ?? '',
          updatedAt: remote?.updatedAt ?? '',
          placeCount: data.places.length,
        ),
        source: download.source,
      );
      return BaganMapSyncResult(BaganMapSyncOutcome.updated, data);
    } catch (_) {
      return BaganMapSyncResult(BaganMapSyncOutcome.failed, cached?.data);
    }
  }
}
