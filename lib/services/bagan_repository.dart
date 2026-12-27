import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/models/bagan_data.dart';
import 'package:bagan_pilgrimage/models/city_catalog.dart';
import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/travel_route.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/catalog_store.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';

class BaganRepository {
  static BaganData? _bundled;

  static Future<BaganData> load() async {
    final local = await loadLocal();
    return await refreshRemote() ?? local;
  }

  static Future<BaganData> loadLocal() async {
    final bundled = await _loadBundled();
    final cached = await CatalogStore.load();
    CatalogRegistry.apply([for (final catalog in cached) catalog.city]);
    return merge(bundled, cached);
  }

  static Future<BaganData?> refreshRemote() async {
    try {
      if (!await JourneySync.refreshOnline()) return null;
      final remote = await ApiClient.instance.catalogs();
      await CatalogStore.save(remote);
      CatalogRegistry.apply([for (final catalog in remote) catalog.city]);
      return merge(await _loadBundled(), remote);
    } catch (_) {
      return null;
    }
  }

  static BaganData merge(BaganData bundled, List<CityCatalog> catalogs) {
    var data = bundled;
    for (final catalog in catalogs) {
      data = data.overlay(
        BaganData(places: catalog.places, routes: catalog.routes),
      );
    }
    return data;
  }

  static Future<BaganData> _loadBundled() async {
    if (_bundled != null) return _bundled!;
    final source = await rootBundle.loadString('BaganMap.json');
    final json = jsonDecode(source) as Map<String, dynamic>;
    final descriptions = <String, String?>{
      for (final raw in json['Tbl_BaganMapInfoDetailData'] as List<dynamic>)
        (raw as Map<String, dynamic>)['Id'] as String:
            raw['Description'] as String?,
    };
    final places = (json['Tbl_BaganMapInfoData'] as List<dynamic>).map((raw) {
      final item = raw as Map<String, dynamic>;
      return Pagoda.fromJson(
        item,
        descriptions[item['Id'] as String],
        cityId: 'bagan',
      );
    }).toList();
    final routes = (json['Tbl_TravelRouteListData'] as List<dynamic>)
        .map(
          (raw) => TravelRoute.fromJson(
            raw as Map<String, dynamic>,
            cityId: 'bagan',
          ),
        )
        .toList();
    return _bundled = BaganData(places: places, routes: routes);
  }
}
